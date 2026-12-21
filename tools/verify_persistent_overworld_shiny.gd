extends Node

## Automated Verification Suite: Persistent Overworld Shinies (v1.3.8)
## Verifies that once a Shiny appears in the overworld, it NEVER disappears until
## it is explicitly caught or defeated:
##  1. Auto-registration in GameState.persistent_overworld_shinies upon overworld spawn
##  2. Timer & far-distance anti-despawn lock
##  3. Repel immunity (Max Repel never scares away or blocks contact with overworld Shinies)
##  4. Survives leaving & re-entering the zone (e.g. going to heal / buy Poke Balls)
##  5. Survives entering & finishing a DIFFERENT wild/trainer battle in the same zone
##  6. Survives Save & Load roundtrip with exact species, level, IVs, nature, position & 3D rig
##  7. Survives FLEEING its own battle + arms post-flee contact grace so player can safely walk away
##  8. Survives BLACKING OUT / LOSING its own battle
##  9. PERMANENTLY REMOVED when CAUGHT ("catch")
## 10. PERMANENTLY REMOVED when DEFEATED ("victory")
## 11. Shaking Grass & Amber Hollow Shiny materialization on flee, Static Chonk 2.0 shiny lock on flee,
##     Shiny Ruin Volcarona flee protection, and Legendary shiny lock on flee
## 12. GameState.reset_new_game() clears all persistent overworld shinies cleanly

var _passed: int = 0
var _failed: int = 0


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		var msg := "[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""]
		print(msg)
		push_error(msg)


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _ready() -> void:
	print("=== AMBER EPOCH v1.3.8 VERIFICATION: PERSISTENT OVERWORLD SHINIES ===")
	GameState.reset_new_game(false)
	GameState.player_starter_id = "kindlony"
	GameState.party = [GameState.create_starter_instance("kindlony", 30)]
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	await _wait_frames(2)

	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene

	# ------------------------------------------------------------------
	# 1. Spawn a Shiny OverworldWildCreature on Route 1 -> Auto-persisted!
	# ------------------------------------------------------------------
	var r1 := r1_ps.instantiate() as OverworldZone2D
	add_child(r1)
	await _wait_frames(4)
	_assert_ok(r1.wild_spawner != null, "Route 1 mounts OverworldWildSpawner")

	var shiny_pos := Vector2(176.0, 368.0)
	var shiny_mon: OverworldWildCreature = r1.wild_spawner.force_spawn_wild_creature(null, "velorix", 6, true, shiny_pos, false)
	await _wait_frames(2)
	_assert_ok(shiny_mon != null and shiny_mon.is_shiny, "Force-spawned overworld Shiny Velorix on Route 1")
	var uid := shiny_mon.persistent_shiny_uid
	_assert_ok(not uid.is_empty() and GameState.has_persistent_overworld_shiny(uid), "Overworld Shiny auto-registers in GameState.persistent_overworld_shinies", "uid=%s" % uid)
	var orig_ivs: Dictionary = (shiny_mon.encounter_dict.get("ivs", {}) as Dictionary).duplicate(true)
	var orig_nature: String = str(shiny_mon.encounter_dict.get("nature", ""))

	# ------------------------------------------------------------------
	# 2. Timer & Distance Anti-Despawn + Repel Immunity
	# ------------------------------------------------------------------
	if is_instance_valid(r1.player):
		r1.player.global_position = Vector2(680.0, 480.0) # Far away (> 96px)
	shiny_mon.age_sec = shiny_mon.max_lifetime_sec * 3.0
	shiny_mon._physics_process(0.1)
	await _wait_frames(2)
	_assert_ok(is_instance_valid(shiny_mon) and not shiny_mon.is_queued_for_deletion(), "Overworld Shiny NEVER auto-despawns past max_lifetime_sec even far from player")

	# Activate Repel with Lv.30 lead vs Lv.6 Shiny & Lv.6 non-Shiny
	GameState.active_repel_steps = 250
	GameState.active_repel_item = "max_repel"
	var normal_mon: OverworldWildCreature = r1.wild_spawner.force_spawn_wild_creature(null, "microrapt", 6, false, Vector2(204.0, 368.0), false)
	await _wait_frames(1)
	_assert_ok(not shiny_mon.is_repelled_by_player(), "Overworld Shiny is 100%% immune to Repel (never scared away or blocked)")
	_assert_ok(normal_mon != null and normal_mon.is_repelled_by_player(), "Non-shiny lower-level wild creature is still properly repelled by Max Repel")
	GameState.active_repel_steps = 0

	# Move shiny slightly to verify live position tracking across zone leave
	var wandered_pos := Vector2(182.0, 374.0)
	shiny_mon.position = wandered_pos

	# ------------------------------------------------------------------
	# 3. Leave Route 1 -> Visit Basalt Haven (e.g. heal / buy balls) -> Return to Route 1!
	# ------------------------------------------------------------------
	r1.queue_free()
	await _wait_frames(4)
	_assert_ok(GameState.has_persistent_overworld_shiny(uid), "Persistent Shiny remains in GameState after leaving Route 1")

	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(4)
	bh.queue_free()
	await _wait_frames(4)

	var r1_re := r1_ps.instantiate() as OverworldZone2D
	add_child(r1_re)
	await _wait_frames(4)
	var found_after_warp: OverworldWildCreature = null
	var count_same_uid := 0
	for c in r1_re.wild_spawner.get_active_wild_creatures():
		if c.persistent_shiny_uid == uid:
			found_after_warp = c
			count_same_uid += 1
	_assert_ok(found_after_warp != null and count_same_uid == 1, "Exact same Shiny reappears (no duplicates) after leaving to town and returning to Route 1")
	_assert_ok(
		found_after_warp != null
		and found_after_warp.species_id == "velorix"
		and found_after_warp.level == 6
		and found_after_warp.is_shiny
		and str(found_after_warp.encounter_dict.get("nature", "")) == orig_nature
		and (found_after_warp.encounter_dict.get("ivs", {}) as Dictionary) == orig_ivs,
		"Restored Shiny preserves exact species, level, nature, IVs & is_shiny=true"
	)
	_assert_ok(
		found_after_warp != null and found_after_warp.position.distance_to(wandered_pos) <= 20.0,
		"Restored Shiny keeps its last wandered overworld position",
		"pos=%s" % str(found_after_warp.position if found_after_warp != null else Vector2.ZERO)
	)

	# ------------------------------------------------------------------
	# 4. Entering & Winning a DIFFERENT Battle on Route 1 does NOT wipe the Shiny!
	# ------------------------------------------------------------------
	GameState.resolve_battle_exit("victory", {
		"mode": "wild",
		"species_id": "microrapt",
		"level": 5,
		"is_shiny": false,
		"encounter": { "species_id": "microrapt", "level": 5, "is_shiny": false },
	}, false)
	_assert_ok(GameState.has_persistent_overworld_shiny(uid), "Winning a different wild battle does NOT clear the persistent overworld Shiny")

	# ------------------------------------------------------------------
	# 5. Save & Load Roundtrip preserves the Overworld Shiny!
	# ------------------------------------------------------------------
	var tmp_save := "user://verify_persistent_shiny_tmp.json"
	var saved_ok := GameState.save_game(tmp_save)
	r1_re.queue_free()
	await _wait_frames(4)
	GameState.reset_new_game(false)
	_assert_ok(not GameState.has_persistent_overworld_shiny(uid), "GameState.reset_new_game() clears persistent_overworld_shinies")
	var loaded_ok := GameState.load_game(tmp_save)
	_assert_ok(saved_ok and loaded_ok and GameState.has_persistent_overworld_shiny(uid), "Save & Load roundtrip preserves persistent overworld Shiny")
	for rm_p in [tmp_save, GameState.get_backup_save_path(tmp_save)]:
		if FileAccess.file_exists(rm_p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(rm_p))

	# ------------------------------------------------------------------
	# 6. FLEEING & BLACKING OUT from the Shiny's battle KEEPS it in the overworld (+ post-flee grace!)
	# ------------------------------------------------------------------
	var r1_flee := r1_ps.instantiate() as OverworldZone2D
	add_child(r1_flee)
	await _wait_frames(4)
	var loaded_shiny: OverworldWildCreature = null
	for c in r1_flee.wild_spawner.get_active_wild_creatures():
		if c.persistent_shiny_uid == uid:
			loaded_shiny = c
			break
	_assert_ok(loaded_shiny != null and loaded_shiny.is_shiny, "Shiny spawns on Route 1 cleanly after load_game()")
	var flee_enc: Dictionary = loaded_shiny.trigger_contact_encounter(r1_flee.player, false)
	_assert_ok(str(flee_enc.get("persistent_shiny_uid", "")) == uid, "Contact encounter passes persistent_shiny_uid into BattleArena context")

	var shiny_battle_ctx := {
		"mode": "wild",
		"species_id": "velorix",
		"level": 6,
		"is_shiny": true,
		"persistent_shiny_uid": uid,
		"encounter": flee_enc,
	}
	# Flee!
	GameState.resolve_battle_exit("flee", shiny_battle_ctx, false)
	_assert_ok(GameState.has_persistent_overworld_shiny(uid), "FLEEING from the Shiny battle keeps it alive in GameState.persistent_overworld_shinies")
	_assert_ok(GameState.recent_fled_shiny_uid == uid, "Fleeing arms post-flee contact grace so player can safely step away")
	r1_flee.queue_free()
	await _wait_frames(4)

	# Simulate return_from_battle placing player right back where they fled from the Shiny!
	GameState.return_overworld_state = {
		"scene_path": "res://scenes/overworld/route_1.tscn",
		"position": wandered_pos,
		"facing": Vector2.DOWN,
	}
	var r1_after_flee := r1_ps.instantiate() as OverworldZone2D
	add_child(r1_after_flee)
	await _wait_frames(4)
	var after_flee_shiny: OverworldWildCreature = null
	for c in r1_after_flee.wild_spawner.get_active_wild_creatures():
		if c.persistent_shiny_uid == uid:
			after_flee_shiny = c
			break
	_assert_ok(after_flee_shiny != null and after_flee_shiny.is_shiny, "Shiny is STILL right there on Route 1 after fleeing")
	_assert_ok(after_flee_shiny != null and after_flee_shiny._contact_grace_sec > 0.5, "Restored Shiny arms post-flee contact grace when player returns on top of it (prevents instant re-trigger trap)")
	# Verify stepping cleanly away (> 32px) clears grace so player can re-engage when ready!
	if after_flee_shiny != null and is_instance_valid(r1_after_flee.player):
		r1_after_flee.player.global_position = after_flee_shiny.global_position + Vector2(48.0, 0.0)
		after_flee_shiny._physics_process(0.05)
	_assert_ok(after_flee_shiny != null and after_flee_shiny._contact_grace_sec == 0.0, "Stepping away clears post-flee grace so player can re-engage whenever ready")

	# Blackout / Loss!
	GameState.resolve_battle_exit("blackout", shiny_battle_ctx, false)
	_assert_ok(GameState.has_persistent_overworld_shiny(uid), "BLACKING OUT / LOSING to the Shiny keeps it alive in GameState.persistent_overworld_shinies")
	r1_after_flee.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 7. CATCHING the Shiny permanently removes it!
	# ------------------------------------------------------------------
	GameState.resolve_battle_exit("catch", shiny_battle_ctx, false)
	_assert_ok(not GameState.has_persistent_overworld_shiny(uid), "CATCHING the Shiny permanently removes it from persistent_overworld_shinies")
	var r1_after_catch := r1_ps.instantiate() as OverworldZone2D
	add_child(r1_after_catch)
	await _wait_frames(4)
	var found_after_catch := false
	for c in r1_after_catch.wild_spawner.get_active_wild_creatures():
		if c.persistent_shiny_uid == uid:
			found_after_catch = true
	_assert_ok(not found_after_catch, "Caught Shiny does NOT respawn on Route 1")

	# ------------------------------------------------------------------
	# 8. DEFEATING a Shiny permanently removes it!
	# ------------------------------------------------------------------
	var shiny_mon2: OverworldWildCreature = r1_after_catch.wild_spawner.force_spawn_wild_creature(null, "sapshell", 7, true, Vector2(210.0, 360.0), false)
	await _wait_frames(2)
	var uid2 := shiny_mon2.persistent_shiny_uid
	_assert_ok(not uid2.is_empty() and GameState.has_persistent_overworld_shiny(uid2), "Second overworld Shiny Sapshell registered cleanly")
	var enc2: Dictionary = shiny_mon2.trigger_contact_encounter(r1_after_catch.player, false)
	GameState.resolve_battle_exit("victory", {
		"mode": "wild",
		"species_id": "sapshell",
		"level": 7,
		"is_shiny": true,
		"persistent_shiny_uid": uid2,
		"encounter": enc2,
	}, false)
	_assert_ok(not GameState.has_persistent_overworld_shiny(uid2), "DEFEATING (KO) the Shiny permanently removes it from persistent_overworld_shinies")
	r1_after_catch.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 9. Shaking Grass Shiny materializes on Flee + Static Chonk/Volcarona/Legendary Shiny Locks
	# ------------------------------------------------------------------
	var pre_cnt := GameState.persistent_overworld_shinies.size()
	var sg_enc := GameState.prepare_wild_encounter("audino", 9, GameState.BASE_SHINY_ODDS, true)
	GameState.resolve_battle_exit("flee", {
		"mode": "wild",
		"species_id": "audino",
		"level": 9,
		"is_shiny": true,
		"is_shaking_grass_phenomenon": true,
		"zone_id": "route_1",
		"habitat_id": "cycad_trail",
		"spawn_pos": [184.0, 344.0],
		"encounter": sg_enc,
	}, false)
	_assert_ok(GameState.persistent_overworld_shinies.size() == pre_cnt + 1, "Fleeing a Shiny Shaking Grass encounter materializes it into the overworld until caught/defeated")

	# Static Chonk 2.0 shiny lock on flee -> stays Shiny until caught/defeated
	GameState.resolve_homage_event_outcome("sleeping_snorlax", "flee", { "is_shiny": true })
	_assert_ok(GameState.has_flag("chonk_2_0_shiny_locked"), "Fleeing Shiny Chonk 2.0 locks it Shiny for re-engagement")
	_assert_ok(bool(ClassicHomagePayloads.build_chonk_roadblock_payload().get("is_shiny", false)), "Re-engaging locked Shiny Chonk 2.0 guarantees Shiny")
	GameState.resolve_homage_event_outcome("sleeping_snorlax", "catch", { "is_shiny": true })
	_assert_ok(not GameState.has_flag("chonk_2_0_shiny_locked") and GameState.sleeping_snorlax_resolved, "Catching Chonk 2.0 resolves roadblock & clears shiny lock")

	# Shiny Ruin Volcarona stays if fled, resolves on catch/victory
	GameState.resolve_homage_event_outcome("ruin_volcarona", "flee", { "is_shiny": true })
	_assert_ok(not GameState.ruin_volcarona_fled_or_ko, "Fleeing a Shiny Ruin Volcarona does NOT despawn it")

	# Shiny Legendary locks shiny on flee, clears on victory/catch
	GameState.resolve_battle_exit("flee", {
		"mode": "wild",
		"is_legendary_encounter": true,
		"legendary_species_id": "articuno",
		"species_id": "articuno",
		"is_shiny": true,
	}, false)
	_assert_ok(GameState.roll_legendary_shiny("articuno", 0), "Fleeing a Shiny Legendary locks it Shiny until caught or defeated")
	GameState.resolve_battle_exit("catch", {
		"mode": "wild",
		"is_legendary_encounter": true,
		"legendary_species_id": "articuno",
		"species_id": "articuno",
		"is_shiny": true,
	}, false)
	_assert_ok(not GameState.has_flag("shiny_locked_legendary_articuno"), "Catching the Shiny Legendary clears its temporary shiny lock")

	# Final clean reset
	GameState.reset_new_game(false)
	_assert_ok(GameState.persistent_overworld_shinies.is_empty(), "Final New Game reset leaves persistent_overworld_shinies empty")

	print("----------------------------------------------------------------------")
	print("PERSISTENT OVERWORLD SHINY SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
