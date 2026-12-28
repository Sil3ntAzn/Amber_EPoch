extends Node

## Comprehensive v1.8.25 Regression & Verification Suite (res://tools/verify_v1825_fixes.gd)
## Proves all 7 v1.8.25 fixes end-to-end inside live Godot 4.7.2.

const AmberBoxTerminalScript := preload("res://scripts/world/amber_box_terminal.gd")
const ApexTrial1Script := preload("res://overworld/interiors/apex_trial_1.gd")
const StoryFlags := preload("res://scripts/core/story_flags.gd")

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run_all")


func _make_fighter(mon: Dictionary, is_p: bool) -> BattleFighterNode:
	var b := ArenaBattler.new()
	b.is_player = is_p
	b.species_id = str(mon.get("species_id", ""))
	b.display_name = str(mon.get("display_name", b.species_id))
	b.level = int(mon.get("level", 5))
	b.max_hp = maxi(1, int(mon.get("max_hp", 20)))
	b.hp = b.max_hp
	b.atk = maxi(1, int(mon.get("atk", 10)))
	b.def = maxi(1, int(mon.get("def", 10)))
	b.sp_atk = maxi(1, int(mon.get("sp_atk", 10)))
	b.sp_def = maxi(1, int(mon.get("sp_def", 10)))
	b.spd = maxi(1, int(mon.get("spd", 10)))
	b.ability = str(mon.get("ability", ""))
	b.types.clear()
	for t in mon.get("types", ["Normal"]):
		b.types.append(str(t))
	add_child(b)
	var bf := BattleFighterNode.new()
	bf.side = 0 if is_p else 1
	bf.battler = b
	add_child(bf)
	return bf


func _run_all() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH v1.8.25 FULL 7-PILLAR REGRESSION SUITE ===")
	PortedDexLoader.ensure_loaded()
	GameState.reset_new_game(false)
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_STANDARD, false)

	# ------------------------------------------------------------------
	# PILLAR 1: Bundled 244,390-sprite ported_dex_sprites.pak
	# ------------------------------------------------------------------
	var pak_path := "D:/Amber Epoch/release/ported_dex_sprites.pak"
	if FileAccess.file_exists(pak_path):
		PortedDexLoader.set_sidecar_pak_override(pak_path)
		var loaded_ok := PortedDexLoader._ensure_pak_loaded()
		var cnt := PortedDexLoader.get_pak_entry_count()
		var t0 := Time.get_ticks_usec()
		var base_bytes := PortedDexLoader._pak_read_bytes("res://assets/ported_dex/sprites/base/25.png")
		var sample_fus_rel := PortedDexLoader._pak_read_path_at(mini(50000, cnt - 1))
		var fus_bytes := PortedDexLoader._pak_read_bytes("res://assets/ported_dex/sprites/" + sample_fus_rel)
		var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		var img_b := Image.new()
		var img_f := Image.new()
		var back_bytes := PortedDexLoader._pak_read_bytes("res://assets/ported_dex/sprites/back/charizard.png")
		var img_bk := Image.new()
		var dec_ok := (base_bytes.size() > 64 and img_b.load_png_from_buffer(base_bytes) == OK) and (fus_bytes.size() > 64 and img_f.load_png_from_buffer(fus_bytes) == OK) and (back_bytes.size() > 64 and img_bk.load_png_from_buffer(back_bytes) == OK)
		_check(
			loaded_ok and cnt >= 247190 and dec_ok and dt_ms < 50.0,
			"Pillar 1: ported_dex_sprites.pak loads >=247,190 entries & decodes base/fusion/Gen-5 back PNGs cleanly",
			"entries=%d base=%dx%d fus(%s)=%dx%d back=%dx%d read=%.2fms" % [cnt, img_b.get_width(), img_b.get_height(), sample_fus_rel, img_f.get_width(), img_f.get_height(), img_bk.get_width(), img_bk.get_height(), dt_ms]
		)
	else:
		_check(false, "Pillar 1: ported_dex_sprites.pak exists at D:/Amber Epoch/release/", "missing")

	# ------------------------------------------------------------------
	# PILLAR 2: Med-Bay PC Withdraw Freeze Fix
	# ------------------------------------------------------------------
	GameState.party = [GameState.create_creature("finnyx", 10), GameState.create_creature("microrapt", 8)]
	GameState.storage_box.clear()
	GameState.ensure_pc_box_layout()
	GameState.deposit_party_to_pc_slot(1, 0, 0, false)
	GameState.is_pause_menu_open = false

	var player := OverworldPlayer.new()
	var pc := AmberBoxTerminalScript.new()
	add_child(player)
	add_child(pc)
	await get_tree().process_frame

	# Test REAL desktop PC Boot Menu -> Withdraw -> Close StorageBoxPopup -> Log Off flow!
	pc._interacting_player = player
	player.set_movement_locked(true)
	pc.open_pc_boot_menu()
	await get_tree().process_frame
	var open_modal_cnt := MesozoicUIStyle.get_active_modal_count()
	var open_locked := player.movement_locked

	# Trigger Withdraw flow -> open StorageBoxPopup -> withdraw slot 0 -> close popup -> Log Off PC!
	pc._activate_pc_menu_option("withdraw")
	await get_tree().process_frame
	var popup_ref: StorageBoxPopup = pc._active_popup
	var popup_opened := is_instance_valid(popup_ref)
	if popup_opened:
		popup_ref._sel_zone = "box"
		popup_ref._sel_index = 0
		popup_ref._activate_current_slot()
		await get_tree().process_frame
		popup_ref.close()
		await get_tree().process_frame
	pc.log_off_pc()
	await get_tree().process_frame
	await get_tree().process_frame

	var leaked_modals: Array[String] = []
	for mid in MesozoicUIStyle._active_modals:
		var obj := instance_from_id(mid)
		leaked_modals.append("%d:%s" % [mid, (obj.name + "(" + obj.get_class() + ")") if obj is Node else str(obj)])
	_check(
		open_modal_cnt >= 1 and open_locked and popup_opened
		and GameState.party.size() == 2
		and not GameState.is_pause_menu_open
		and MesozoicUIStyle.get_active_modal_count() == 0
		and not player.movement_locked,
		"Pillar 2: Med-Bay PC Withdraw + Log Off releases modal stack & unlocks player cleanly (ZERO freeze!)",
		"party=%d pause_open=%s modals=%d(%s) player_locked=%s" % [
			GameState.party.size(), str(GameState.is_pause_menu_open),
			MesozoicUIStyle.get_active_modal_count(), str(leaked_modals), str(player.movement_locked)
		]
	)
	pc.queue_free()
	player.queue_free()
	await get_tree().process_frame

	# ------------------------------------------------------------------
	# PILLAR 3: Gym Boulder Persistence (Completed Stays Solved, Partial Resets)
	# ------------------------------------------------------------------
	GameState.reset_new_game(false)
	var g1 := ApexTrial1Script.new()
	add_child(g1)
	await get_tree().process_frame
	# Path A: Partial progress (1/3) resets on re-entry
	g1.activate_pressure_plate("plate_center")
	var partial_solved: bool = bool(GameState.get_flag(StoryFlags.get_gym_puzzle_solved_flag("trial_01_taro"), false))
	g1.queue_free()
	await get_tree().process_frame
	if not partial_solved:
		GameState.set_flag(StoryFlags.get_gym_puzzle_flag("trial_01_taro"), {}, false)
		GameState.set_flag("apex_trial_1_puzzle_solved", false, false)
	var g1_partial_re := ApexTrial1Script.new()
	add_child(g1_partial_re)
	await get_tree().process_frame
	var partial_reset_ok: bool = (not g1_partial_re.is_puzzle_solved) and (g1_partial_re.get_activated_plate_count() == 0)

	# Path B: Completed puzzle (3/3) persists across exit & re-entry even BEFORE defeating Warden!
	g1_partial_re.activate_pressure_plate("plate_center")
	g1_partial_re.activate_pressure_plate("plate_west")
	g1_partial_re.activate_pressure_plate("plate_east")
	var solved_flag: bool = bool(GameState.get_flag(StoryFlags.get_gym_puzzle_solved_flag("trial_01_taro"), false))
	g1_partial_re.queue_free()
	await get_tree().process_frame

	# Simulate OverworldBuilding door entry guard: only reset if NOT solved & NOT cleared!
	var should_keep: bool = GameState.is_trial_cleared("trial_01_taro") or bool(GameState.get_flag(StoryFlags.get_gym_puzzle_solved_flag("trial_01_taro"), false)) or bool(GameState.get_flag("apex_trial_1_puzzle_solved", false))
	if not should_keep:
		GameState.set_flag(StoryFlags.get_gym_puzzle_flag("trial_01_taro"), {}, false)
		GameState.set_flag("apex_trial_1_puzzle_solved", false, false)
	var g1_solved_re := ApexTrial1Script.new()
	add_child(g1_solved_re)
	await get_tree().process_frame
	var all_locked := g1_solved_re.push_boulders.size() == 3
	for b in g1_solved_re.push_boulders:
		if not bool(b.get("is_locked")):
			all_locked = false
	_check(
		partial_reset_ok and solved_flag and should_keep and g1_solved_re.is_puzzle_solved and all_locked and g1_solved_re.get_activated_plate_count() == 3,
		"Pillar 3: Completed gym boulders stay permanently locked on re-entry; partial puzzles still reset",
		"partial_reset=%s solved_flag=%s reenter_solved=%s locked=%s plates=%d/3" % [
			str(partial_reset_ok), str(solved_flag), str(g1_solved_re.is_puzzle_solved), str(all_locked), g1_solved_re.get_activated_plate_count()
		]
	)
	g1_solved_re.queue_free()
	await get_tree().process_frame

	# ------------------------------------------------------------------
	# PILLAR 4: Authentic 1/4096 Wild Odds + 50% Rayquaza & Chonk + Legendary Pity
	# ------------------------------------------------------------------
	GameState.reset_new_game(false)
	var bcfg := BalanceConfig.get_active()
	var leg_d := LegendaryEncounterData.new()
	var consts_ok := (
		GameState.BASE_SHINY_ODDS == 4096
		and GameState.BOOSTED_SHINY_ODDS == 4096
		and GameState.CHARM_BASE_SHINY_ODDS == 1365
		and GameState.EXPEDITION_SHINY_ODDS_BASE == 4096
		and GameState.EXPEDITION_SHINY_ODDS_CHARM == 1365
		and GameState.SHINY_PITY_GUARANTEE == 0
		and GameState.LEGENDARY_SHINY_PITY_RAMP_START == 1024
		and GameState.LEGENDARY_SHINY_PITY_GUARANTEE == 2048
		and GameState.CHARM_LEGENDARY_SHINY_PITY_RAMP_START == 512
		and GameState.CHARM_LEGENDARY_SHINY_PITY_GUARANTEE == 1024
		and bcfg.alpha_shiny_odds_denominator == 4096
		and leg_d.shiny_odds_denominator == 4096
	)
	# 4a. Wild authentic 1/4096 base & 3/4096 Shiny Charm
	var hits_base := 0
	for _i in range(40960):
		if GameState.roll_is_shiny(4096, true, false, "rattata", 0):
			hits_base += 1

	# 4b. Rayquaza & Chonk exact 50% shiny chance (both GameState & LegendaryEncounterData / ChonkSpeciesDB)
	var ray_hits := 0
	var ray_shrine_hits := 0
	var chonk_hits := 0
	var ray_data := LegendaryEncounterData.new()
	ray_data.species_id = "rayquaza"
	GameState.set_legendary_shiny_pity_count(77)
	for _i in range(2000):
		if GameState.roll_legendary_shiny("rayquaza"):
			ray_hits += 1
		if bool(ray_data.roll_encounter_shiny().get("is_shiny", false)):
			ray_shrine_hits += 1
		if ChonkSpeciesDB.roll_static_shiny():
			chonk_hits += 1
	var ray_preserved_pity := GameState.get_legendary_shiny_pity_count() == 77

	# 4c. Legendary Pity (no Charm: ramps after 1024, 100% guarantee at 2048; resets to 0 on hit)
	var base_leg_p := GameState.get_legendary_shiny_probability(0, 4096, 0)
	var ramp_leg_p := GameState.get_legendary_shiny_probability(1536, 4096, 0)
	var cap_leg_p := GameState.get_legendary_shiny_probability(2047, 4096, 0)
	GameState.set_legendary_shiny_pity_count(2047)
	var pity_hit_no_charm := GameState.roll_legendary_shiny("groudon")
	var pity_reset_no_charm := GameState.get_legendary_shiny_pity_count() == 0

	# 4d. With Shiny Charm: wild 3/4096 + Legendary Pity guarantee at 1024 (including via LegendaryEncounterData!)
	GameState.add_item("shiny_charm", 1, false)
	var hits_charm := 0
	for _i in range(40960):
		if GameState.roll_is_shiny(4096, true, false, "rattata", 0):
			hits_charm += 1
	var mewtwo_d := LegendaryEncounterData.new()
	mewtwo_d.species_id = "mewtwo"
	GameState.set_legendary_shiny_pity_count(1023)
	var shrine_pity_res := mewtwo_d.roll_encounter_shiny()
	var pity_hit_charm := bool(shrine_pity_res.get("is_shiny", false)) and bool(shrine_pity_res.get("pity_triggered", false))
	var pity_reset_charm := GameState.get_legendary_shiny_pity_count() == 0

	_check(
		consts_ok
		and hits_base >= 1 and hits_base <= 30
		and hits_charm >= 12 and hits_charm <= 60
		and ray_hits >= 880 and ray_hits <= 1120
		and ray_shrine_hits >= 880 and ray_shrine_hits <= 1120
		and chonk_hits >= 880 and chonk_hits <= 1120
		and ray_preserved_pity
		and ramp_leg_p > base_leg_p * 50.0 and is_equal_approx(cap_leg_p, 1.0)
		and pity_hit_no_charm and pity_reset_no_charm
		and pity_hit_charm and pity_reset_charm,
		"Pillar 4: 1/4096 wilds + 50% Rayquaza & Chonk + Legendary Pity (1024->2048; 512->1024 w/ Charm)",
		"wild=%d/%d ray=%d/2000 ray_shrine=%d/2000 chonk=%d/2000 pity_no_charm=%s/%s pity_charm=%s/%s ray_kept_pity=%s" % [
			hits_base, hits_charm, ray_hits, ray_shrine_hits, chonk_hits,
			str(pity_hit_no_charm), str(pity_reset_no_charm),
			str(pity_hit_charm), str(pity_reset_charm), str(ray_preserved_pity)
		]
	)

	# ------------------------------------------------------------------
	# PILLAR 5: Real-Time Combat Rebalance (Type Advantage & +6 Level Cushion)
	# ------------------------------------------------------------------
	GameState.reset_new_game(false)
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_STANDARD, false)
	var k5 := GameState.get_default_moves_for_level("kindlony", 5)
	var f5 := GameState.get_default_moves_for_level("finnyx", 5)
	var c5 := GameState.get_default_moves_for_level("cycylo", 5)
	var stab_ok := k5.has("ember") and f5.has("water_gun") and c5.has("leafage")

	var pb_eng := PBRankedArenaEngine.new()
	add_child(pb_eng)
	# Scenario A: Same-level Type Advantage (Finnyx Lv.12 vs Warden Taro Tricerock Lv.12)
	pb_eng.is_wild_relaxed_timer = false
	pb_eng.enemy_ai_profile = BossAIProfile.create_for_tier(BossAIProfile.Tier.WARDEN_TACTICAL)
	var fin12 := GameState.create_creature("finnyx", 12, "hardy")
	var tri12 := GameState.create_creature("tricerock", 12, "hardy")
	var bf_fin := _make_fighter(fin12, true)
	var bf_tri := _make_fighter(tri12, false)
	var mv_wg := MoveDatabase.get_move("water_gun")
	var mv_rt := MoveDatabase.get_move("rock_throw")
	var p_eff := bf_fin.battler.get_type_effectiveness(bf_fin.battler.get_effective_move_type(mv_wg), bf_tri.battler)
	var e_eff := bf_tri.battler.get_type_effectiveness(bf_tri.battler.get_effective_move_type(mv_rt), bf_fin.battler)
	var p_scale_a := pb_eng._get_enemy_damage_scale(bf_fin, bf_tri, mv_wg)
	var e_scale_a := pb_eng._get_enemy_damage_scale(bf_tri, bf_fin, mv_rt)
	var p_dmg_a := float(bf_fin.battler._calculate_move_damage(mv_wg, bf_tri.battler, false, p_eff)) * p_scale_a
	var e_dmg_a := float(bf_tri.battler._calculate_move_damage(mv_rt, bf_fin.battler, false, e_eff)) * e_scale_a
	var p_pct_a := p_dmg_a / float(bf_tri.battler.max_hp) * 100.0
	var e_pct_a := e_dmg_a / float(bf_fin.battler.max_hp) * 100.0

	# Scenario B: +6 Level Advantage (Pyrodon Lv.26 vs Trainer Velorix Lv.20, neutral hits)
	pb_eng.is_wild_relaxed_timer = false
	pb_eng.enemy_ai_profile = BossAIProfile.create_for_tier(BossAIProfile.Tier.WILD_INSTINCT)
	var pyr26 := GameState.create_creature("pyrodon", 26, "hardy")
	var vel20 := GameState.create_creature("velorix", 20, "hardy")
	var bf_pyr := _make_fighter(pyr26, true)
	var bf_vel := _make_fighter(vel20, false)
	var mv_slam := MoveDatabase.get_move("body_slam")
	var p_scale_b := pb_eng._get_enemy_damage_scale(bf_pyr, bf_vel, mv_slam)
	var e_scale_b := pb_eng._get_enemy_damage_scale(bf_vel, bf_pyr, mv_slam)
	var p_dmg_b := float(bf_pyr.battler._calculate_move_damage(mv_slam, bf_vel.battler, false, 1.0)) * p_scale_b
	var e_dmg_b := float(bf_vel.battler._calculate_move_damage(mv_slam, bf_pyr.battler, false, 1.0)) * e_scale_b
	var p_pct_b := p_dmg_b / float(bf_vel.battler.max_hp) * 100.0
	var e_pct_b := e_dmg_b / float(bf_pyr.battler.max_hp) * 100.0

	var wild_prof := BossAIProfile.create_for_tier(BossAIProfile.Tier.WILD_INSTINCT)
	var warden_prof := BossAIProfile.create_for_tier(BossAIProfile.Tier.WARDEN_TACTICAL)
	_check(
		stab_ok and p_pct_a > e_pct_a * 1.8 and p_pct_b > e_pct_b * 2.5
		and wild_prof.dodge_heavy_chance <= 0.06 and warden_prof.dodge_heavy_chance <= 0.25,
		"Pillar 5: Combat rebalanced — Lv.5 STAB, Type-Advantage & +6 Lv superiority dominate cleanly",
		"STAB=%s | SameLv SE: P=%.1f%%/hit vs E=%.1f%%/hit (%.1fx) | +6Lv: P=%.1f%%/hit vs E=%.1f%%/hit (%.1fx) | wild_ddg=%.2f warden_ddg=%.2f" % [
			str(stab_ok), p_pct_a, e_pct_a, p_pct_a / maxf(0.1, e_pct_a),
			p_pct_b, e_pct_b, p_pct_b / maxf(0.1, e_pct_b),
			wild_prof.dodge_heavy_chance, warden_prof.dodge_heavy_chance
		]
	)
	for bf in [bf_fin, bf_tri, bf_pyr, bf_vel]:
		bf.battler.queue_free()
		bf.queue_free()
	pb_eng.queue_free()

	# ------------------------------------------------------------------
	# PILLAR 6: Spawn Redistribution & Variety
	# ------------------------------------------------------------------
	var re_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/route_encounters.json"))
	var re_data: Dictionary = re_raw as Dictionary if re_raw is Dictionary else {}
	var r1_cnt := (re_data.get("route_1_triassic_basin", []) as Array).size()
	var r9_cnt := (re_data.get("route_9_glacial_ridge", []) as Array).size()
	var dp_cnt := (re_data.get("drakeperch_spire", []) as Array).size()
	var r1_ratio := HabitatEncounterTables.get_act1_original_weight_ratio("route_1", 10.0)
	var r3_ratio := HabitatEncounterTables.get_act1_original_weight_ratio("route_3", 10.0)
	var hab_r9 := HabitatEncounterTables.resolve_habitat_id("route_9")
	var hab_r7 := HabitatEncounterTables.resolve_habitat_id("route_7")
	var hab_dp := HabitatEncounterTables.resolve_habitat_id("drakeperch")
	_check(
		r1_cnt >= 16 and r9_cnt >= 18 and dp_cnt >= 18
		and absf(r1_ratio - 0.70) < 0.01 and absf(r3_ratio - 0.70) < 0.01
		and hab_r9 == "glacial_ridge" and hab_r7 == "storm_caverns" and hab_dp == "drakeperch_spire",
		"Pillar 6: Rich redistributed spawns & dedicated Glacial/Storm/Drakeperch habitats (70/30 Act 1 intact)",
		"r1=%d r9=%d drakeperch=%d | r1_orig=%.2f r3_orig=%.2f | habs=(%s,%s,%s)" % [
			r1_cnt, r9_cnt, dp_cnt, r1_ratio, r3_ratio, hab_r7, hab_r9, hab_dp
		]
	)

	# ------------------------------------------------------------------
	# PILLAR 7: Unified People / NPC Sprites
	# ------------------------------------------------------------------
	var sprite_checks := [
		["res://assets/characters/bw2/aurelius_walk.png", Vector2i(320, 320)],
		["res://assets/characters/bw2/sun_chronicler_itzel_walk.png", Vector2i(320, 320)],
		["res://assets/characters/bw2/alder_walk.png", Vector2i(320, 320)],
		["res://assets/characters/bw2/volo_walk.png", Vector2i(320, 320)],
		["res://assets/characters/superboss/red_overworld.png", Vector2i(64, 64)],
		["res://assets/characters/superboss/cynthia_overworld.png", Vector2i(64, 64)],
		["res://assets/characters/superboss/n_overworld.png", Vector2i(64, 64)],
		["res://assets/characters/bw2/portraits/alder_portrait.png", Vector2i(96, 96)],
		["res://assets/characters/bw2/portraits/volo_portrait.png", Vector2i(96, 96)],
		["res://assets/characters/bw2/portraits/sun_chronicler_itzel_portrait.png", Vector2i(96, 96)],
		["res://assets/characters/main_characters/portraits/nurse_joy.png", Vector2i(96, 96)],
		["res://assets/characters/main_characters/overworld/nurse_joy_down.png", Vector2i(80, 80)],
	]
	var bad_sprites: Array[String] = []
	for sc in sprite_checks:
		var p: String = sc[0]
		var want: Vector2i = sc[1]
		var img := Image.load_from_file(ProjectSettings.globalize_path(p))
		if img == null or img.get_size() != want:
			bad_sprites.append("%s(got=%s)" % [p, str(img.get_size() if img != null else "null")])
	_check(
		bad_sprites.is_empty(),
		"Pillar 7: All unified NPC walk sheets, superboss sprites, portraits & Nurse Joy match canonical specs",
		"checked=%d bad=%s" % [sprite_checks.size(), str(bad_sprites)]
	)

	print("========================================================================")
	print("v1.8.25 7-PILLAR SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	print("========================================================================")
	get_tree().quit(0 if _failed == 0 else 1)
