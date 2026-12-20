extends Node

## End-to-End GPU Verification for Necrozma Forms & Ultra Burst Addendum (Strict Defeat Gate)
## Verifies:
##  1. Data & item registrations (pokemon_data.json 800_dusk/800_dawn/800_ultra, items.json, RelicManager)
##  2. Official form cries (cry_800, cry_800_dusk, cry_800_dawn, cry_800_ultra, loop=false + user://custom_sfx/ override)
##  3. Strict `ultra_necrozma_defeated` lock (no shop / Antiquarian / early-register bypass!)
##  4. Megalo Tower Summit Phase A (Before Defeat): darkened spire -> Ultra Burst flash -> Lv.85 Aura-boosted uncatchable Ultra Necrozma
##  5. BattleArena live boss fight: uncatchable orb deflection, +1 all-stat Aura boost, victory sets `ultra_necrozma_defeated = true`,
##     immediately drops N-Solarizer, N-Lunarizer & Ultranecrozium Z, and shows bronze-and-navy HD-2D victory dialogue!
##  6. Megalo Tower Summit Phase B (After Defeat): stabilized lighting + catchable Base Necrozma (#800) with Shiny aura support!
##  7. N-Solarizer & N-Lunarizer fusion/separation (Party + AmberBox) + Ultranecrozium Z battle-entry Ultra Burst + adaptive damage math
##  8. BattleArenaShowcase.tscn "NECROZMA FORMS (4)" + [U] Ultra Burst + [S] Shiny + Light That Burns the Sky 3-stage VFX + zero leaks

const CAP_DIR := "res://_visual_check"
const CAP_MEGALO_BOSS := "res://_visual_check/necrozma_megalo_ultra.png"
const CAP_MEGALO_POST_SHINY := "res://_visual_check/necrozma_megalo_post_defeat_shiny.png"
const CAP_BOSS_VICTORY_DLG := "res://_visual_check/necrozma_boss_victory_dialogue.png"
const CAP_SHOW_DUSK := "res://_visual_check/showcase_necrozma_dusk_mane.png"
const CAP_SHOW_DAWN := "res://_visual_check/showcase_necrozma_dawn_wings.png"
const CAP_SHOW_ULTRA_SHINY := "res://_visual_check/showcase_necrozma_ultra_shiny.png"
const CAP_SHOW_LTBS_VFX := "res://_visual_check/showcase_necrozma_ltbs_vfx.png"

var _pass_count: int = 0
var _fail_count: int = 0
var _failures: Array[String] = []


func _assert_ok(cond: bool, msg: String) -> void:
	if cond:
		_pass_count += 1
		print("  [PASS] %s" % msg)
	else:
		_fail_count += 1
		_failures.append(msg)
		push_error("  [FAIL] %s" % msg)


func _ready() -> void:
	print("=== VERIFY NECROZMA FORMS & ULTRA BURST ADDENDUM (STRICT DEFEAT GATE) ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAP_DIR))
	await get_tree().process_frame

	_verify_data_and_items()
	_verify_official_form_cries()
	_verify_strict_pre_defeat_lock()
	await _verify_megalo_tower_boss_and_post_defeat_flow()
	_verify_fusion_and_ultra_burst()
	_verify_adaptive_damage_math()
	await _verify_showcase_and_vfx()

	print("=== NECROZMA ADDENDUM SUMMARY: %d PASS / %d FAIL ===" % [_pass_count, _fail_count])
	if _fail_count > 0:
		for f in _failures:
			print("  FAILURE: %s" % f)
		get_tree().quit(1)
	else:
		get_tree().quit(0)


func _verify_data_and_items() -> void:
	print("-- 1. Data & Item Registration --")
	var pd_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokemon_data.json"))
	_assert_ok(pd_raw is Dictionary, "pokemon_data.json parses cleanly")
	if pd_raw is Dictionary:
		var pd := pd_raw as Dictionary
		for key_id: String in ["800_dusk", "800_dawn", "800_ultra"]:
			_assert_ok(pd.has(key_id), "pokemon_data.json has entry '%s'" % key_id)
		_assert_ok((pd["800_dusk"] as Dictionary).get("type", []) == ["Psychic", "Steel"], "800_dusk is Psychic/Steel")
		_assert_ok((pd["800_dawn"] as Dictionary).get("type", []) == ["Psychic", "Ghost"], "800_dawn is Psychic/Ghost")
		_assert_ok((pd["800_ultra"] as Dictionary).get("type", []) == ["Psychic", "Dragon"], "800_ultra is Psychic/Dragon")

	var items_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	_assert_ok(items_raw is Dictionary, "items.json parses cleanly")
	if items_raw is Dictionary:
		var ki: Dictionary = (items_raw as Dictionary).get("key_items", {}) as Dictionary
		var hr: Dictionary = (items_raw as Dictionary).get("held_relics", {}) as Dictionary
		_assert_ok(ki.has("n_solarizer") and ki.has("n_lunarizer"), "items.json registers n_solarizer & n_lunarizer")
		_assert_ok(hr.has("ultranecrozium_z"), "items.json registers ultranecrozium_z")

	_assert_ok(RelicManager.has_relic_def("ultranecrozium_z"), "RelicManager registers ultranecrozium_z")
	_assert_ok(RelicManager.get_relic_icon_texture("ultranecrozium_z") != null, "Ultranecrozium Z icon texture resolves")
	_assert_ok(MoveDatabase.get_move("light_that_burns_the_sky") != null and MoveDatabase.get_move("light_that_burns_the_sky").power == 200, "MoveDatabase registers Light That Burns the Sky (Power 200)")
	_assert_ok(MesozoicVFXManager.is_legendary_3stage_move("photon_geyser") and MesozoicVFXManager.is_legendary_3stage_move("sunsteel_strike") and MesozoicVFXManager.is_legendary_3stage_move("moongeist_beam") and MesozoicVFXManager.is_legendary_3stage_move("light_that_burns_the_sky"), "All 4 Necrozma signature moves are 3-stage bespoke VFX")


func _last_cry_audit_path(expected_id: String) -> String:
	var log_arr: Variant = AudioManager.get("_playback_audit_log")
	if log_arr is Array:
		var arr := log_arr as Array
		for i in range(arr.size() - 1, -1, -1):
			var row: Dictionary = arr[i] as Dictionary
			if str(row.get("category", "")) == "cry" and (expected_id.is_empty() or str(row.get("id", "")).to_lower() == expected_id.to_lower()):
				return str(row.get("path", ""))
	return ""


func _verify_official_form_cries() -> void:
	print("-- 2. Official Necrozma Form Cries --")
	var expected := {
		"necrozma": "cry_800",
		"necrozma_dusk_mane": "cry_800_dusk",
		"necrozma_dawn_wings": "cry_800_dawn",
		"necrozma_ultra": "cry_800_ultra",
	}
	for form_k in expected.keys():
		var stem := str(expected[form_k])
		var ogg_p := "res://assets/audio/cries/%s.ogg" % stem
		_assert_ok(FileAccess.file_exists(ogg_p), "Cry file exists on disk: %s" % ogg_p)
		var sp := AudioManager.play_cry(form_k)
		var resolved_path := _last_cry_audit_path(form_k)
		var is_non_loop := true
		if sp != null and sp.stream is AudioStreamOggVorbis:
			is_non_loop = not (sp.stream as AudioStreamOggVorbis).loop
		_assert_ok(sp != null and resolved_path.ends_with(stem + ".ogg") and is_non_loop, "AudioManager.play_cry('%s') resolves %s.ogg (loop=false)" % [form_k, stem])

	var ultra_dict := { "species_id": "necrozma", "current_form_id": "necrozma_ultra" }
	var dsp := AudioManager.play_cry(ultra_dict)
	_assert_ok(dsp != null and _last_cry_audit_path("necrozma_ultra").ends_with("cry_800_ultra.ogg"), "AudioManager.play_cry(Dict) resolves current_form_id -> cry_800_ultra.ogg")

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://custom_sfx"))
	var src_bytes := FileAccess.get_file_as_bytes("res://assets/audio/cries/cry_800_ultra.ogg")
	var override_p := "user://custom_sfx/cry_800_ultra.ogg"
	var wf := FileAccess.open(override_p, FileAccess.WRITE)
	if wf != null:
		wf.store_buffer(src_bytes)
		wf.close()
	AudioManager.play_cry("necrozma_ultra")
	_assert_ok(_last_cry_audit_path("necrozma_ultra").begins_with("user://custom_sfx/"), "user://custom_sfx/ override takes priority for cry_800_ultra.ogg")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(override_p))


func _verify_strict_pre_defeat_lock() -> void:
	print("-- 3. Strict Pre-Defeat Gate (No Shop or Early-Register Bypass) --")
	GameState.reset_for_new_game(false)
	GameState.mark_species_caught("necrozma", false, false)
	GameState.mark_species_caught("solgaleo", false, false)
	GameState.mark_species_caught("lunala", false, false)
	GameState.add_relic_shards(99, false)
	_assert_ok(not bool(GameState.get_flag("ultra_necrozma_defeated", false)), "New Game starts with ultra_necrozma_defeated == false")
	_assert_ok(LegendaryFormManager.award_necrozma_prism_kit(GameState).is_empty(), "award_necrozma_prism_kit() returns empty before Ultra Necrozma is defeated")
	_assert_ok(LegendaryFormManager.grant_rewards_for_captured_species("necrozma", GameState).is_empty(), "Early Necrozma capture/registration does NOT bypass ultra_necrozma_defeated lock")
	var ant_buy := GameState.buy_antiquarian_relic("ultranecrozium_relic", 15, false)
	_assert_ok(not bool(ant_buy.get("ok", false)) and str(ant_buy.get("reason", "")) == "ultra_necrozma_locked", "Relic Antiquarian strictly blocks Ultranecrozium purchase before Ultra Necrozma defeat")


func _verify_megalo_tower_boss_and_post_defeat_flow() -> void:
	print("-- 4. Megalo Tower Summit: Mandatory Lv.85 Boss -> Victory Drops -> Catchable Base Necrozma --")
	GameState.reset_for_new_game(false)
	var lead := GameState.create_creature("kindlony", 85)
	GameState.party = [lead]

	# PHASE A: Before Defeat -> Darkened Spire -> Ultra Burst -> Lv.85 Uncatchable Aura-Boosted Boss
	var asm_script := load("res://scripts/world/canon_domain_assembler.gd") as Script
	var asm := asm_script.new() as CanonDomainAssembler
	asm.fallback_legendary_id = "necrozma"
	asm.launch_battle_on_complete = false
	add_child(asm)
	await get_tree().process_frame
	await get_tree().process_frame

	_assert_ok(asm.world_env != null and asm.world_env.environment.ambient_light_energy < 0.60, "Pre-defeat Megalo Tower opens in darkened light-drained spire (ambient %.2f)" % asm.world_env.environment.ambient_light_energy)
	var cap_boss := { "ok": false }
	var ctx_boss: Dictionary = await asm.trigger_canon_grand_entrance({
		"fast_mode": true,
		"force_shiny": false,
		"skip_battle_launch": true,
		"on_climax_capture": func() -> void:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img != null and img.save_png(ProjectSettings.globalize_path(CAP_MEGALO_BOSS)) == OK:
				cap_boss["ok"] = true
	})
	_assert_ok(bool(cap_boss["ok"]) and FileAccess.file_exists(CAP_MEGALO_BOSS), "Captured Pre-Defeat Ultra Necrozma Boss Intro PNG")
	_assert_ok(int(ctx_boss.get("level", 0)) == 85 and str(ctx_boss.get("boss_form_id", "")) == "necrozma_ultra", "Boss battle launches Ultra Necrozma at Lv.85")
	_assert_ok(bool(ctx_boss.get("is_ultra_necrozma_boss", false)) and int(ctx_boss.get("aura_boost_all_stats", 0)) == 1, "Boss context flags is_ultra_necrozma_boss + Aura-boosted all stats (+1)")
	var catch_boss := GameState.can_use_catch_orb_in_battle(ctx_boss)
	_assert_ok(not bool(catch_boss.get("allowed", true)) and str(catch_boss.get("reason", "")) == "ultra_necrozma_boss", "Ultra Necrozma boss strictly blocks Capture Orbs (uncatchable boss phase)")
	asm.queue_free()
	await get_tree().process_frame

	# LIVE BATTLEARENA BOSS FIGHT: verify Aura-boosted stats, then win -> flag + 3 drops + bronze-and-navy dialogue!
	GameState.pending_battle_context = ctx_boss.duplicate(true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var eb: ArenaBattler = arena.enemy_battler
	_assert_ok(is_instance_valid(eb) and eb.current_form_id == "necrozma_ultra" and eb.level == 85 and eb.ability == "neuroforce", "BattleArena spawns Lv.85 Ultra Necrozma (Neuroforce)")
	var all_boosted := true
	for st_k: String in ["atk", "def", "sp_atk", "sp_def", "spd"]:
		if int(eb.stat_stages.get(st_k, 0)) < 1:
			all_boosted = false
	_assert_ok(all_boosted, "BattleArena applies +1 Aura boost to all 5 stats on Ultra Necrozma boss")

	# Defeat Ultra Necrozma!
	await get_tree().create_timer(0.65).timeout
	EpochMedalManager.dismiss_active_toast()
	arena.call("_on_battle_victory", {}, {})
	await get_tree().create_timer(0.18).timeout
	_assert_ok(bool(GameState.get_flag("ultra_necrozma_defeated", false)), "Defeating Ultra Necrozma sets GameState.flags['ultra_necrozma_defeated'] = true")
	_assert_ok(int(GameState.bag.get("n_solarizer", 0)) >= 1 and int(GameState.bag.get("n_lunarizer", 0)) >= 1 and int(GameState.bag.get("ultranecrozium_z", 0)) >= 1, "Defeating Ultra Necrozma immediately drops N-Solarizer, N-Lunarizer & Ultranecrozium Z")
	_assert_ok(is_instance_valid(arena._ultra_necrozma_victory_dlg) and arena._ultra_necrozma_victory_dlg.visible, "Defeat & victory-drop dialogue opens in unified bronze-and-navy HD-2D dialogue box (res://ui/dialogue_box.tscn)")
	await RenderingServer.frame_post_draw
	var v_img := get_viewport().get_texture().get_image()
	_assert_ok(v_img != null and v_img.save_png(ProjectSettings.globalize_path(CAP_BOSS_VICTORY_DLG)) == OK, "Captured Ultra Necrozma Victory Drops Dialogue PNG")
	arena.queue_free()
	await get_tree().process_frame

	# PHASE B: After Defeat -> Stabilized Lighting + Catchable Base Necrozma (#800) with Full Shiny Aura Support!
	var asm_post := asm_script.new() as CanonDomainAssembler
	asm_post.fallback_legendary_id = "necrozma"
	asm_post.launch_battle_on_complete = false
	add_child(asm_post)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_ok(asm_post.world_env != null and asm_post.world_env.environment.ambient_light_energy >= 0.90, "Post-defeat Megalo Tower opens with stabilized lighting (ambient %.2f)" % asm_post.world_env.environment.ambient_light_energy)
	var cap_post := { "ok": false }
	var ctx_post: Dictionary = await asm_post.trigger_canon_grand_entrance({
		"fast_mode": true,
		"force_shiny": true,
		"skip_battle_launch": true,
		"on_climax_capture": func() -> void:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img != null and img.save_png(ProjectSettings.globalize_path(CAP_MEGALO_POST_SHINY)) == OK:
				cap_post["ok"] = true
	})
	_assert_ok(not asm_post._necrozma_ultra_burst_active and str(ctx_post.get("boss_form_id", "")) == "", "Post-defeat Megalo Tower presents base Necrozma (#800) without boss lock")
	var catch_post := GameState.can_use_catch_orb_in_battle(ctx_post)
	_assert_ok(bool(catch_post.get("allowed", false)) and bool(ctx_post.get("is_shiny", false)), "Post-defeat Base Necrozma is catchable and supports full Shiny aura")
	_assert_ok(bool(cap_post["ok"]) and FileAccess.file_exists(CAP_MEGALO_POST_SHINY), "Captured Post-Defeat Shiny Base Necrozma Pedestal PNG")
	asm_post.queue_free()
	await get_tree().process_frame


func _verify_fusion_and_ultra_burst() -> void:
	print("-- 5. N-Solarizer, N-Lunarizer, AmberBox Fusion & Ultranecrozium Z Ultra Burst --")
	var necro := GameState.create_creature("necrozma", 75)
	necro["is_shiny"] = true
	necro["moves"] = ["photon_geyser", "psychic", "dragon_pulse", "earth_power"]
	var solg := GameState.create_creature("solgaleo", 75)
	var luna := GameState.create_creature("lunala", 75)
	GameState.party = [necro, solg]
	GameState.storage_box = [luna]

	var f_dusk := LegendaryFormManager.fuse_legendary_pair(0, 1, "n_solarizer", false, GameState)
	_assert_ok(bool(f_dusk.get("ok", false)) and str(GameState.party[0].get("current_form_id", "")) == "necrozma_dusk_mane", "N-Solarizer fuses Necrozma + Solgaleo -> Dusk Mane Necrozma")
	_assert_ok(str(GameState.party[0].get("ability", "")) == "prism_armor" and bool(GameState.party[0].get("is_shiny", false)), "Dusk Mane retains is_shiny and gains Prism Armor")
	_assert_ok((GameState.party[0].get("moves", []) as Array).has("sunsteel_strike"), "Dusk Mane upgrades Photon Geyser -> Sunsteel Strike")

	var b_test := ArenaBattler.new()
	add_child(b_test)
	b_test.species_id = "necrozma"
	b_test.current_form_id = "necrozma_dusk_mane"
	b_test.held_item = "ultranecrozium_z"
	b_test.level = 75
	b_test.max_hp = 260
	b_test.hp = 260
	b_test.moves = [MoveDatabase.get_move("sunsteel_strike"), MoveDatabase.get_move("psychic")]
	var entry_fd := LegendaryFormManager.check_battle_entry_transform(b_test)
	_assert_ok(str(entry_fd.get("form_id", "")) == "necrozma_ultra", "Ultranecrozium Z triggers Ultra Burst on battle entry for Dusk Mane Necrozma")
	var burst_res := LegendaryFormManager.apply_live_battle_form_transform(b_test, entry_fd, GameState)
	_assert_ok(bool(burst_res.get("ok", false)) and b_test.current_form_id == "necrozma_ultra" and b_test.ability == "neuroforce" and b_test.types == ["Psychic", "Dragon"], "Ultra Burst sets Psychic/Dragon + Neuroforce")
	var has_ltbs := false
	for m in b_test.moves:
		if m != null and m.move_id == "light_that_burns_the_sky":
			has_ltbs = true
	_assert_ok(has_ltbs, "Ultra Burst upgrades signature move -> Light That Burns the Sky")
	LegendaryFormManager.revert_prml_state(b_test, GameState)
	_assert_ok(b_test.current_form_id == "necrozma_dusk_mane" and b_test.moves[0].move_id == "sunsteel_strike", "Ultra Burst reverts cleanly after battle")
	b_test.queue_free()

	var sep1 := LegendaryFormManager.separate_legendary_fusion(0, false, GameState)
	_assert_ok(bool(sep1.get("ok", false)) and str(GameState.party[0].get("current_form_id", "")) == "" and GameState.party.size() == 2, "N-Solarizer separates Dusk Mane cleanly")
	var f_dawn := LegendaryFormManager.fuse_with_amber_box_donor(0, 0, "n_lunarizer", false, GameState)
	_assert_ok(bool(f_dawn.get("ok", false)) and str(GameState.party[0].get("current_form_id", "")) == "necrozma_dawn_wings", "N-Lunarizer fuses Party Necrozma + AmberBox Lunala -> Dawn Wings Necrozma")
	_assert_ok(str(GameState.party[0].get("ability", "")) == "prism_armor" and (GameState.party[0].get("moves", []) as Array).has("moongeist_beam"), "Dawn Wings has Prism Armor + Moongeist Beam")
	var sep2 := LegendaryFormManager.separate_legendary_fusion(0, false, GameState)
	_assert_ok(bool(sep2.get("ok", false)) and str(GameState.party[0].get("current_form_id", "")) == "", "N-Lunarizer separates Dawn Wings cleanly")


func _verify_adaptive_damage_math() -> void:
	print("-- 6. Adaptive Photon Geyser & Light That Burns the Sky Stat Scaling --")
	var atk_b := ArenaBattler.new()
	var def_b := ArenaBattler.new()
	add_child(atk_b)
	add_child(def_b)
	atk_b.level = 75
	atk_b.species_id = "necrozma"
	atk_b.types = ["Psychic", "Dragon"]
	def_b.level = 75
	def_b.species_id = "chonk_2_0"
	def_b.types = ["Normal"]
	def_b.def = 260
	def_b.sp_def = 80
	for mid: String in ["photon_geyser", "light_that_burns_the_sky"]:
		var mv := MoveDatabase.get_move(mid)
		atk_b.atk = 240
		atk_b.sp_atk = 120
		var dmg_phys_branch: int = int(atk_b._calculate_move_damage(mv, def_b, false, 1.0))
		atk_b.atk = 120
		atk_b.sp_atk = 240
		var dmg_spec_branch: int = int(atk_b._calculate_move_damage(mv, def_b, false, 1.0))
		_assert_ok(dmg_spec_branch > int(float(dmg_phys_branch) * 2.2), "%s adapts between Atk/Def (%d) and SpA/SpD (%d)" % [mid, dmg_phys_branch, dmg_spec_branch])
	atk_b.queue_free()
	def_b.queue_free()


func _verify_showcase_and_vfx() -> void:
	print("-- 7. BattleArenaShowcase NECROZMA FORMS (4), [U] Ultra Burst & Light That Burns the Sky VFX --")
	var sc_ps := load("res://scenes/debug/BattleArenaShowcase.tscn") as PackedScene
	var sc := sc_ps.instantiate() as BattleArenaShowcase
	add_child(sc)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var necro_cat_idx := sc._category_keys.find("NECROZMA FORMS (4)")
	_assert_ok(necro_cat_idx >= 0, "BattleArenaShowcase includes 'NECROZMA FORMS (4)' tab")

	EpochMedalManager.dismiss_active_toast()
	sc.set_category_and_entry(necro_cat_idx, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_ok(not (await sc.capture_visual_check(CAP_SHOW_DUSK)).is_empty(), "Captured Dusk Mane Showcase PNG")

	sc.set_category_and_entry(necro_cat_idx, 2)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_ok(not (await sc.capture_visual_check(CAP_SHOW_DAWN)).is_empty(), "Captured Dawn Wings Showcase PNG")

	sc.toggle_ultra_burst()
	sc.toggle_shiny()
	await get_tree().create_timer(0.65).timeout
	var eb: ArenaBattler = sc.arena.get("enemy_battler") as ArenaBattler
	_assert_ok(is_instance_valid(eb) and eb.current_form_id == "necrozma_ultra" and eb.is_shiny, "[U] Ultra Burst + [S] Shiny transforms live into Shiny Ultra Necrozma")
	_assert_ok(not (await sc.capture_visual_check(CAP_SHOW_ULTRA_SHINY)).is_empty(), "Captured Shiny Ultra Necrozma Showcase PNG")

	var vfx_done := { "ok": false }
	var run_vfx := func() -> void:
		await sc.trigger_current_vfx(false, 0.35)
		vfx_done["ok"] = true
	run_vfx.call()
	await get_tree().create_timer(0.72).timeout
	_assert_ok(not (await sc.capture_visual_check(CAP_SHOW_LTBS_VFX)).is_empty(), "Captured Light That Burns the Sky mid-impact VFX PNG")
	var wait_t := 0.0
	while not bool(vfx_done["ok"]) and wait_t < 3.0:
		await get_tree().process_frame
		wait_t += get_process_delta_time()
	await get_tree().process_frame
	var vfx_layer := sc.arena.get_node_or_null(MesozoicVFXManager.VFX_LAYER_NAME)
	var vroot := vfx_layer.get_node_or_null("VFXRoot") if is_instance_valid(vfx_layer) else null
	var lingering := 0
	if is_instance_valid(vroot):
		for ch in vroot.get_children():
			if ch.name.begins_with("LightThatBurnsTheSkySeq_"):
				lingering += 1
	_assert_ok(lingering == 0, "Light That Burns the Sky cleans up deterministically (0 leaked seq nodes)")

	sc.queue_free()
	await get_tree().process_frame
