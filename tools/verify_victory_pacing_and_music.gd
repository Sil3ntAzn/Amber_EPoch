extends Node

## Automated Verification Suite: Authentic Pokémon Victory Music & Celebration Pacing (v1.3.9)
## Verifies:
##  1. Official ported Pokémon victory themes (victory_wild, victory_trainer, victory_boss)
##     pause battle BGM completely, loop seamlessly on the BGM bus, and resolve from real audio files.
##  2. Layering short celebration chimes (level_up, item_get) during victory music NEVER stops
##     the victory theme or un-pauses battle BGM.
##  3. Catch Fanfare pauses battle BGM and automatically segues into looping victory_wild on finish.
##  4. Trainer / Boss / Wild victories give true Pokémon celebration pacing (celebration beat before
##     showing the reward panel + anti-mash guard on CONTINUE) and play the right victory cue.
##  5. Wild Stun-to-Catch keeps the arena unobstructed until Stun-Catch finishes or is skipped, then
##     plays faint + celebration beat + victory summary cleanly.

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


func _save_shot(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var dir_p := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"
		DirAccess.make_dir_recursive_absolute(dir_p)
		img.save_png(dir_p + "/" + filename)
		print("[SHOT] Saved %s/%s (%dx%d)" % [dir_p, filename, img.get_width(), img.get_height()])


func _ready() -> void:
	print("=== AMBER EPOCH v1.3.9 VERIFICATION: POKÉMON VICTORY MUSIC & PACING ===")
	GameState.reset_new_game(false)
	GameState.player_starter_id = "kindlony"
	GameState.party = [GameState.create_starter_instance("kindlony", 15)]
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	await _wait_frames(2)

	# ------------------------------------------------------------------
	# 1. AudioManager Victory Theme Playback, BGM Pausing & Looping
	# ------------------------------------------------------------------
	AudioManager.play_bgm("battle_trainer", 0.0)
	await _wait_frames(2)
	var deck := AudioManager.get_active_bgm_deck()
	_assert_ok(deck != null and deck.playing and not deck.stream_paused, "Battle BGM starts cleanly before victory")

	for vid in ["victory_wild", "victory_trainer", "victory_boss"]:
		var jp := AudioManager.play_jingle(vid)
		var is_loop := false
		if jp != null and jp.stream is AudioStreamOggVorbis:
			is_loop = (jp.stream as AudioStreamOggVorbis).loop
		elif jp != null and jp.stream is AudioStreamMP3:
			is_loop = (jp.stream as AudioStreamMP3).loop
		_assert_ok(
			jp != null and AudioManager.is_victory_music_playing() and AudioManager.active_jingle_id == vid and is_loop,
			"Ported Pokémon '%s' plays & loops seamlessly" % vid,
			"bus=%s paused_bgm=%s" % [str(jp.bus if jp != null else &""), str(deck.stream_paused if deck != null else false)]
		)
		_assert_ok(deck != null and deck.stream_paused, "Battle BGM is fully paused (zero audio clash) during '%s'" % vid)

	# ------------------------------------------------------------------
	# 2. Level-Up / Item-Get Overlay NEVER Kills Victory Music!
	# ------------------------------------------------------------------
	AudioManager.play_jingle("victory_trainer")
	await _wait_frames(2)
	var ov_lv := AudioManager.play_jingle("level_up")
	_assert_ok(
		ov_lv == AudioManager._overlay_jingle_player
		and AudioManager.is_victory_music_playing()
		and AudioManager.active_jingle_id == "victory_trainer"
		and deck != null and deck.stream_paused,
		"Playing 'level_up' during victory layers on overlay deck without killing victory_trainer or un-pausing battle BGM"
	)
	var ov_item := AudioManager.play_jingle("item_get")
	_assert_ok(
		ov_item == AudioManager._overlay_jingle_player
		and AudioManager.is_victory_music_playing()
		and AudioManager.active_jingle_id == "victory_trainer",
		"Playing 'item_get' during victory preserves looping victory_trainer"
	)

	# ------------------------------------------------------------------
	# 3. Catch Fanfare -> Seamless Wild Victory Music Segue!
	# ------------------------------------------------------------------
	AudioManager.stop_jingle()
	AudioManager.play_bgm("battle_wild", 0.0)
	await _wait_frames(2)
	AudioManager.play_catch_fanfare("victory_wild")
	_assert_ok(AudioManager.active_jingle_id == "catch_fanfare" and AudioManager._queued_post_catch_victory_id == "victory_wild", "Catch fanfare pauses battle BGM & queues victory_wild segue")
	_assert_ok(AudioManager.get_active_bgm_deck().stream_paused, "Battle BGM is paused during Catch Fanfare")
	# Simulate Catch Fanfare finishing -> must automatically transition to looping victory_wild!
	AudioManager._on_jingle_finished()
	_assert_ok(AudioManager.is_victory_music_playing() and AudioManager.active_jingle_id == "victory_wild", "Catch Fanfare segues seamlessly into looping Pokémon victory_wild theme")
	_assert_ok(AudioManager.get_active_bgm_deck().stream_paused, "Battle BGM stays paused after catch->victory segue")
	AudioManager.stop_jingle()
	_assert_ok(not AudioManager.is_victory_music_playing() and AudioManager._queued_post_catch_victory_id.is_empty(), "stop_jingle() cleanly stops victory music & clears queued segue")

	# ------------------------------------------------------------------
	# 4. Trainer Victory Pacing Beat + Anti-Mash Guard in ArenaBattleScene
	# ------------------------------------------------------------------
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "verify_scout_kian",
		"trainer_name": "Scout Kian",
		"prize_money": 320,
		"roster": [{ "species_id": "velorix", "level": 4 }],
		"habitat_id": "cycad_trail",
	}
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.enable_stun_to_catch = false
	arena.show_level_up_ui = false
	arena.force_victory_pacing_in_headless = true
	add_child(arena)
	await _wait_frames(4)

	# Trigger Trainer KO!
	arena._on_battle_victory({ "total": 120, "levels_gained": 0 }, { "total": 320 })
	await _wait_frames(2)
	_assert_ok(arena.last_victory_music_id == "victory_trainer" and AudioManager.active_jingle_id == "victory_trainer", "Trainer battle victory plays official Pokémon victory_trainer theme")
	_assert_ok(not arena._victory_panel.visible, "Victory panel waits through the post-KO celebration beat (does NOT slam open on frame 0)")

	# Wait for the 1.65s celebration beat to reveal the victory panel
	await get_tree().create_timer(1.85).timeout
	await _wait_frames(2)
	_assert_ok(arena._victory_panel.visible, "Victory panel appears cleanly after the Pokémon celebration beat")
	_assert_ok(arena._victory_title_label != null and "SCOUT KIAN" in arena._victory_title_label.text, "Victory header displays classic Pokémon 'YOU DEFEATED <TRAINER>!' banner", arena._victory_title_label.text if arena._victory_title_label != null else "")
	_assert_ok(arena._victory_continue_btn.disabled and arena._victory_continue_lock_timer > 0.1, "CONTINUE button arms anti-mash guard so stray attack presses cannot skip victory")

	# Wait for the 0.85s anti-mash guard to unlock CONTINUE!
	await get_tree().create_timer(0.95).timeout
	await _wait_frames(2)
	_assert_ok(not arena._victory_continue_btn.disabled and arena._victory_continue_lock_timer <= 0.0, "CONTINUE button unlocks smoothly after anti-mash guard")
	_assert_ok(AudioManager.is_victory_music_playing() and AudioManager.active_jingle_id == "victory_trainer", "Official victory_trainer music stays playing smoothly while reading victory screen")
	await _save_shot("v139_trainer_victory_panel.png")
	arena.queue_free()
	AudioManager.stop_jingle()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 5. Boss Victory -> victory_boss & Wild Stun-Catch Pacing -> victory_wild
	# ------------------------------------------------------------------
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "warden_taro_test",
		"trainer_name": "Warden Taro",
		"is_apex_trial": true,
		"prize_money": 2400,
		"roster": [{ "species_id": "tricerock", "level": 12 }],
		"habitat_id": "volcanic_caldera",
	}
	var boss_arena := arena_ps.instantiate() as ArenaBattleScene
	boss_arena.enable_stun_to_catch = false
	boss_arena.show_level_up_ui = false
	boss_arena.force_victory_pacing_in_headless = false
	add_child(boss_arena)
	await _wait_frames(4)
	boss_arena._on_battle_victory({ "total": 450, "levels_gained": 0 }, { "total": 2400 })
	_assert_ok(boss_arena.last_victory_music_id == "victory_boss" and AudioManager.active_jingle_id == "victory_boss", "Apex Warden / Boss victory plays official looping Pokémon victory_boss theme")
	boss_arena.queue_free()
	AudioManager.stop_jingle()
	await _wait_frames(4)

	# Wild KO with Stun-to-Catch enabled: panel stays unobstructed during Stun-Catch, then reveals after stun ends!
	GameState.pending_battle_context = {
		"mode": "wild",
		"species_id": "velorix",
		"level": 5,
		"encounter": GameState.prepare_wild_encounter("velorix", 5, GameState.BASE_SHINY_ODDS, false),
		"habitat_id": "cycad_trail",
	}
	var wild_arena := arena_ps.instantiate() as ArenaBattleScene
	wild_arena.enable_stun_to_catch = true
	wild_arena.stun_to_catch_duration = 0.65
	wild_arena.show_level_up_ui = false
	wild_arena.force_victory_pacing_in_headless = true
	add_child(wild_arena)
	await _wait_frames(4)
	wild_arena._on_battle_victory({ "total": 90, "levels_gained": 0 }, { "total": 0 })
	await _wait_frames(2)
	_assert_ok(wild_arena.last_victory_music_id == "victory_wild" and AudioManager.active_jingle_id == "victory_wild", "Wild battle victory plays official looping Pokémon victory_wild theme")
	_assert_ok(wild_arena.is_enemy_stunned_for_catch and not wild_arena._victory_panel.visible, "Wild Stun-Catch keeps arena unobstructed while Stun-Catch timer is active")
	await get_tree().create_timer(1.75).timeout
	await _wait_frames(2)
	_assert_ok(not wild_arena.is_enemy_stunned_for_catch and wild_arena._victory_panel.visible, "Wild victory panel appears cleanly after Stun-Catch + faint beat finish")
	wild_arena.queue_free()
	AudioManager.stop_jingle()
	await _wait_frames(3)

	GameState.reset_new_game(false)
	print("----------------------------------------------------------------------")
	print("VICTORY MUSIC & PACING SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
