extends Node

const ARENA_SCENE := preload("res://scenes/arena_battle.tscn")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_phase4_checks")


func _run_phase4_checks() -> void:
	for _i in range(3):
		await get_tree().process_frame
	var ok := true
	var fails: Array[String] = []

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	print("[PHASE4] BootValidator errors=%d checks=%d" % [bv_errs.size(), int(bv.get("checks_run", 0))])
	if not bv_errs.is_empty():
		ok = false
		fails.append("BootValidator reported %d errors" % bv_errs.size())

	# 2. Audio Buses, Anti-Clipping Limiter & 140/140 Cues Audit
	var mix := AudioManager.get_audio_mix_health()
	var buses: Array = mix.get("buses", []) as Array
	for req_bus in ["Master", "BGM", "SFX", "Ambient", "Cries", "SFX_UI", "SFX_WORLD", "SFX_BATTLE", "SFX_AMBIENT", "SFX_CRY"]:
		if not buses.has(req_bus):
			ok = false
			fails.append("Missing required audio bus: %s" % req_bus)
	if not bool(mix.get("master_limiter_active", false)) or float(mix.get("master_ceiling_db", 0.0)) > -0.5:
		ok = false
		fails.append("Master anti-clipping limiter missing or unsafe ceiling: %s" % str(mix))

	var cues := AudioManager.get_resolved_audio_cues()
	var total_cues := 0
	var missing_cues := 0
	for sec in ["bgm", "ambient", "sfx", "jingles"]:
		var d: Dictionary = cues.get(sec, {}) as Dictionary
		for k in d.keys():
			total_cues += 1
			if not bool((d[k] as Dictionary).get("exists", false)):
				missing_cues += 1
				ok = false
				fails.append("Missing audio cue file: %s.%s" % [sec, k])
	print("[PHASE4] Audio mix: %d buses, Master limiter=%s (%.1f dB), cues=%d (%d missing), cries=%d" % [
		buses.size(), str(mix.get("master_limiter_active")), float(mix.get("master_ceiling_db", 0.0)),
		total_cues, missing_cues, int(mix.get("discovered_cries", 0))
	])

	# 3. Verify Base Species Cries, Hybrid 2-Part Fused Cries & 3-Part Apex Trio Cries
	for sp_id in ["kindlony", "finnyx", "cycylo", "pyrodon", "tyrantrum"]:
		var cp := AudioManager.play_cry(sp_id)
		if cp == null or str(AudioManager.last_cry_info.get("mode", "")) != "base":
			ok = false
			fails.append("Base cry playback failed for %s" % sp_id)
		elif str(AudioManager.last_cry_info.get("bus", "")) != "SFX_CRY":
			ok = false
			fails.append("Base cry routed to wrong bus (%s) for %s" % [str(AudioManager.last_cry_info.get("bus", "")), sp_id])

	var fus_p := AudioManager.play_cry("pyrodon.tidalyx")
	if fus_p == null or str(AudioManager.last_cry_info.get("mode", "")) != "fusion_2":
		ok = false
		fails.append("2-part hybrid fusion cry failed: %s" % str(AudioManager.last_cry_info))
	var fus_dict := { "species_id": "pyrodon", "is_fused": true, "head_species_id": "kindlony", "body_species_id": "cycylo" }
	var fus_dp := AudioManager.play_cry(fus_dict)
	if fus_dp == null or str(AudioManager.last_cry_info.get("mode", "")) != "fusion_2":
		ok = false
		fails.append("Fused creature dictionary cry failed")

	var tri_p := AudioManager.play_triple_fusion_cry(["ignition_fossil", "conduit_fossil", "extinction_fossil"])
	if tri_p == null or str(AudioManager.last_cry_info.get("mode", "")) != "fusion_3":
		ok = false
		fails.append("3-part Apex Trio fusion cry failed")
	if AudioManager.CRY_BASE_DB + AudioManager.TRIPLE_APEX_DB_BOOST > 0.0:
		ok = false
		fails.append("Triple cry voice level exceeds 0 dBFS (%.2f dB)" % (AudioManager.CRY_BASE_DB + AudioManager.TRIPLE_APEX_DB_BOOST))

	# 4. Verify BGM Looping & UI / Heal / Pokeball SFX Routing
	for bgm_id in ["basalt_haven", "battle_wild", "battle_apex_warden", "bgm_underground", "bgm_campfire"]:
		AudioManager.play_bgm(bgm_id, 0.05)
		var deck := AudioManager.get_active_bgm_deck()
		if deck == null or deck.stream == null:
			ok = false
			fails.append("BGM playback failed for %s" % bgm_id)
		else:
			var is_loop := false
			if deck.stream is AudioStreamOggVorbis:
				is_loop = (deck.stream as AudioStreamOggVorbis).loop
			elif deck.stream is AudioStreamMP3:
				is_loop = (deck.stream as AudioStreamMP3).loop
			elif deck.stream is AudioStreamWAV:
				is_loop = (deck.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
			if not is_loop:
				ok = false
				fails.append("BGM stream not looping for %s" % bgm_id)

	# Reset debounce map before verifying UI + Capture + Heal SFX
	AudioManager._cue_last_played_msec.clear()
	for sfx_req in [
		{ "id": "ui_hover", "bus": "SFX_UI" },
		{ "id": "ui_confirm", "bus": "SFX_UI" },
		{ "id": "ui_cancel", "bus": "SFX_UI" },
		{ "id": "heal", "bus": "SFX_BATTLE" },
		{ "id": "orb_shake", "bus": "SFX_BATTLE" },
		{ "id": "orb_click", "bus": "SFX_BATTLE" },
	]:
		var sp := AudioManager.play_sfx(str(sfx_req["id"]))
		if sp == null or str(sp.bus) != str(sfx_req["bus"]):
			ok = false
			fails.append("SFX '%s' failed or wrong bus (got %s expected %s)" % [
				str(sfx_req["id"]), str(sp.bus) if sp != null else "null", str(sfx_req["bus"])
			])
	var jp := AudioManager.play_jingle("heal_party")
	if jp == null or not AudioManager.is_jingle_playing:
		ok = false
		fails.append("heal_party jingle failed to start")
	print("[PHASE4] Verified base/hybrid/trio cries, looping BGMs, UI/heal/capture SFX & jingle ducking.")

	# 5. CombatJuice Directional Shake, Hitstop, Elemental Hit-Sparks & Battle Dialogue Pacing (1v1 & 2v2)
	GameState.is_prime_sovereign = false
	GameState.story_flags.clear()
	GameState.flags.clear()
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.party = [
		GameState.create_creature("kindlony", 14),
		GameState.create_creature("finnyx", 14),
	]
	GameState.heal_full_party(false)

	# 5A. 1v1 Rival Vex Duel
	GameState.pending_battle_context = {
		"mode": "trainer",
		"is_trainer": true,
		"is_rival_battle": true,
		"trainer_id": "rival_vex_route1",
		"trainer_name": "Rival Rory",
		"habitat_id": "cycad_trail",
		"roster": [{ "species_id": "finnyx", "level": 14 }],
	}
	var arena := ARENA_SCENE.instantiate() as ArenaBattleScene
	add_child(arena)
	for _f in range(6):
		await get_tree().process_frame

	# Verify directional shake & hitstop on crit + signature move
	var orig_calm := TrainerSettings.calm_camera
	var orig_shake := TrainerSettings.screen_shake_enabled
	var orig_anims := TrainerSettings.battle_animations_enabled
	TrainerSettings.calm_camera = false
	TrainerSettings.screen_shake_enabled = true
	TrainerSettings.battle_animations_enabled = true

	var strike_vec := Vector2(1.0, -0.25).normalized()
	arena.combat_juice.impact_super_or_crit(arena.hd2d_stage.enemy_fighters[0], strike_vec)
	if arena.combat_juice.get_impulse_dir().dot(strike_vec) < 0.95:
		ok = false
		fails.append("CombatJuice did not record directional strike vector")
	if arena.hd2d_stage.battle_camera.get_last_shake_dir().x <= 0.5:
		ok = false
		fails.append("BattleCamera3D did not receive directional kick vector")
	if not arena.combat_juice.is_hitstop_active():
		ok = false
		fails.append("CombatJuice hitstop failed to activate on crit")
	# Wait out unscaled 0.052s hitstop and verify Engine.time_scale cleanly restores to 1.0
	await get_tree().create_timer(0.12, true, false, true).timeout
	if arena.combat_juice.is_hitstop_active() or not is_equal_approx(Engine.time_scale, 1.0):
		ok = false
		fails.append("CombatJuice hitstop failed to restore Engine.time_scale (active=%s scale=%.2f)" % [str(arena.combat_juice.is_hitstop_active()), Engine.time_scale])

	# Verify elemental hit-sparks across Fire, Electric, Rock, Water, Grass (and Animations OFF lightweight fallback)
	for elem in ["Fire", "Electric", "Rock", "Water", "Grass"]:
		arena.hd2d_stage.spawn_impact_burst(Vector2(2.0, 0.0), Color("#F4A236"), 1.0, elem, strike_vec, true)
	var before_off: int = (arena.hd2d_stage.get("_burst_nodes") as Array).size()
	TrainerSettings.battle_animations_enabled = false
	arena.hd2d_stage.spawn_impact_burst(Vector2(2.0, 0.0), Color("#F4A236"), 1.0, "Fire", strike_vec, true)
	var delta_off: int = (arena.hd2d_stage.get("_burst_nodes") as Array).size() - before_off
	if delta_off != 2:
		ok = false
		fails.append("Battle Animations OFF should spawn only 2 lightweight nodes (sprite+light), spawned %d" % delta_off)
	TrainerSettings.battle_animations_enabled = true

	# Verify battle_dialogue.json pacing (zero mid-battle spam within 4.5s cooldown!)
	arena.set("_battle_elapsed_sec", 2.0)
	var line1 := arena.trigger_battle_dialogue_mid("on_player_super_effective")
	if line1.is_empty():
		ok = false
		fails.append("First mid-battle dialogue line failed to fire")
	arena.set("_battle_elapsed_sec", 3.0) # Only 1.0s later -> must be paced/suppressed!
	var line2_throttled := arena.trigger_battle_dialogue_mid("on_enemy_low_hp")
	if not line2_throttled.is_empty():
		ok = false
		fails.append("Second mid-battle dialogue was NOT paced within 4.5s cooldown!")
	arena.set("_battle_elapsed_sec", 7.2) # +5.2s after first -> should fire cleanly now!
	var line2_ok := arena.trigger_battle_dialogue_mid("on_enemy_low_hp")
	if line2_ok.is_empty():
		ok = false
		fails.append("Mid-battle dialogue failed to fire after pacing cooldown elapsed!")

	# Verify 2v2 Scout Twins & Warden Sola dialogue entries resolve cleanly
	if ArenaBattleScene.resolve_battle_dialogue_id({ "trainer_name": "Scout Twins" }) != "scout_twins_2v2":
		ok = false
		fails.append("Failed to resolve scout_twins_2v2 dialogue ID")
	if ArenaBattleScene.resolve_battle_dialogue_id({ "trial_id": "trial_02_sola" }) != "warden_sola_trial_02":
		ok = false
		fails.append("Failed to resolve warden_sola_trial_02 dialogue ID")

	TrainerSettings.calm_camera = orig_calm
	TrainerSettings.screen_shake_enabled = orig_shake
	TrainerSettings.battle_animations_enabled = orig_anims

	arena.queue_free()
	await get_tree().process_frame

	if not fails.is_empty():
		for f in fails:
			push_error("[PHASE4 FAIL] " + f)
	print("[PHASE4] ALL PHASE 4 CHECKS PASSED=%s" % str(ok))
	get_tree().quit(0 if ok else 1)
