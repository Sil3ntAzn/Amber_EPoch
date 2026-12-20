extends Node

## End-to-End Verification & Visual Capture for Shadow & Spin-Off Exclusive Anomalies:
##   1. BootValidator (0 errors)
##   2. ExclusiveAnomaliesDB (5 anomalies + signature moves + typings + is_shadow)
##   3. Shadow Aura real-time combat math (+20% outgoing dmg, -10% Def/SpD, nearest-neighbor CPUParticles2D flames)
##   4. Suppressor Armor (10 Shards at Antiquarian) -> Mewtwo <-> Armored Mewtwo (Psychic/Steel)
##   5. Shadow Core (10 Shards at Antiquarian) -> Corrupted Rift defeat gate + Lugia/Ho-Oh/Dialga toggles
##   6. Crystal Onix static spawn in SparkcragCaverns.tscn + Water Absorb immunity & heal
##   7. 5th Corrupted Rift tier unlock after echoes_of_the_accord + _has_valid_ported_sprite() guardrail
##   8. Live BattleArena showcase vs Shadow Lugia (XD001) Lv.86 -> 94_shadow_lugia_battle.png (+ 94b_corrupted_rift_ui.png)

const OUT_94_BATTLE := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/94_shadow_lugia_battle.png"
const OUT_94B_RIFT := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/94b_corrupted_rift_ui.png"
const TMP_SAVE := "user://tmp_94_exclusive_anomalies_verify.json"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _chk(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _count_stylebox_flats(node: Node) -> int:
	var n := 0
	if node is Control:
		var c := node as Control
		for sname in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
			if c.has_theme_stylebox_override(sname) and (c.get_theme_stylebox(sname) is StyleBoxFlat):
				n += 1
	for ch in node.get_children():
		n += _count_stylebox_flats(ch)
	return n


func _run_all() -> void:
	print("=== VERIFY 94: SHADOW & EXCLUSIVE ANOMALIES ===")

	# 1. BootValidator
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	_chk(bv_errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(bv.get("checks_run", 0)))
	if not bv_errs.is_empty():
		for e in bv_errs:
			printerr("  BootValidator: %s" % str(e))

	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.main_story_act = 3
	GameState.set_flag("champion_defeated", true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.add_relic_shards(30, false)

	# 2. All 5 Exclusive Anomalies registered cleanly
	ExclusiveAnomaliesDB.reload()
	var ids := ExclusiveAnomaliesDB.get_all_ids()
	_chk(
		ids.size() == 5 and ExclusiveAnomaliesDB.is_shadow_species("shadow_lugia")
		and ExclusiveAnomaliesDB.is_shadow_species("shadow_ho_oh")
		and ExclusiveAnomaliesDB.is_shadow_species("primal_dialga")
		and not ExclusiveAnomaliesDB.is_shadow_species("armored_mewtwo")
		and not ExclusiveAnomaliesDB.is_shadow_species("crystal_onix"),
		"ExclusiveAnomaliesDB registers all 5 variants with exact is_shadow flags"
	)

	# 3. Shadow Aura combat math: +20% outgoing damage, -10% Def/SpD, nearest-neighbor CPUParticles2D flames
	var atk_norm := ArenaBattler.new()
	var atk_sh := ArenaBattler.new()
	var def_norm := ArenaBattler.new()
	var def_sh := ArenaBattler.new()
	for b: ArenaBattler in [atk_norm, atk_sh, def_norm, def_sh]:
		b.species_id = "lugia"
		b.types.assign(["Normal"])
		b.ability = "pressure"
		b.level = 80
		b.max_hp = 500
		b.hp = 500
		b.atk = 150
		b.def = 150
		b.sp_atk = 150
		b.sp_def = 150
		b.spd = 120
		add_child(b)
	atk_sh.is_shadow = true
	atk_sh.set_shadow_aura_active(true)
	def_sh.is_shadow = true
	def_sh.set_shadow_aura_active(true)

	var mv_test := MoveVFXData.create_move("qa_shadow_math", "Shadow Pulse", "Dark", MoveVFXData.Category.SPECIAL, 100, 1.0)
	var dmg_norm := float(atk_norm._calculate_move_damage(mv_test, def_norm, false))
	var dmg_sh_out := float(atk_sh._calculate_move_damage(mv_test, def_norm, false))
	var dmg_sh_def := float(atk_norm._calculate_move_damage(mv_test, def_sh, false))
	var out_ratio := dmg_sh_out / maxf(1.0, dmg_norm)
	var def_ratio := dmg_sh_def / maxf(1.0, dmg_norm)
	var sh_def_mult := def_sh.get_stat_stage_multiplier("def")
	var sh_spd_mult := def_sh.get_stat_stage_multiplier("sp_def")
	var sh_p := atk_sh.find_child("ShadowAuraFlameParticles", false, false) as CPUParticles2D
	_chk(
		absf(out_ratio - 1.20) < 0.03 and absf(def_ratio - (1.0 / 0.90)) < 0.03
		and is_equal_approx(sh_def_mult, 0.90) and is_equal_approx(sh_spd_mult, 0.90)
		and sh_p != null and sh_p.emitting and sh_p.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"Shadow Aura math verified (+20%% dmg: %.2fx, -10%% Def/SpD: %.2fx inc / %.2fx stat) + NEAREST flame aura" % [out_ratio, def_ratio, sh_def_mult]
	)
	for b in [atk_norm, atk_sh, def_norm, def_sh]:
		b.queue_free()

	# 4. Suppressor Armor Antiquarian purchase (10 Shards) + Mewtwo <-> Armored Mewtwo form swap
	GameState.mark_species_caught("mewtwo", false, false)
	var buy_armor := GameState.buy_antiquarian_relic("suppressor_armor", -1, false)
	var mw := GameState.create_creature("mewtwo", 84)
	mw["is_shiny"] = true
	GameState.party = [mw]
	var eq_armor: Dictionary = GameState.equip_held_item_from_bag(0, "suppressor_armor", false)
	var after_eq: Dictionary = GameState.party[0] as Dictionary
	var armored_ok := (
		bool(buy_armor.get("ok", false)) and int(buy_armor.get("shards_spent", 0)) == 10
		and bool(eq_armor.get("ok", false))
		and str(after_eq.get("current_form_id", "")) == "armored_mewtwo"
		and (after_eq.get("types", []) as Array) == ["Psychic", "Steel"]
		and bool(after_eq.get("is_shiny", false))
	)
	GameState.unequip_held_item_to_bag(0, false)
	var after_uneq: Dictionary = GameState.party[0] as Dictionary
	var revert_ok := str(after_uneq.get("current_form_id", "")).is_empty() and (after_uneq.get("types", []) as Array) == ["Psychic"]
	_chk(armored_ok and revert_ok, "Suppressor Armor (10 Shards) swaps Mewtwo <-> Armored Mewtwo (Psychic/Steel, preserves Shiny)")

	# Re-equip suppressor_armor onto Mewtwo (non-shiny) for the live battle capture!
	mw["is_shiny"] = false
	GameState.party = [mw]
	GameState.equip_held_item_from_bag(0, "suppressor_armor", false)

	# 5. Corrupted Rift tier gating (locked before echoes_of_the_accord step 4, unlocked at step 4) + Shadow Core toggle
	GameState.set_side_story_step("echoes_of_the_accord", 3, false)
	var locked_before := not SideStoryManager.is_rift_tier_unlocked("corrupted_rift")
	var buy_core_locked := GameState.buy_antiquarian_relic("shadow_core", -1, false)
	GameState.set_side_story_step("echoes_of_the_accord", 4, false)
	var unlocked_after := SideStoryManager.is_rift_tier_unlocked("corrupted_rift")
	var buy_core_ok := GameState.buy_antiquarian_relic("shadow_core", -1, false)
	_chk(
		locked_before and not bool(buy_core_locked.get("ok", false))
		and unlocked_after and bool(buy_core_ok.get("ok", false)) and int(buy_core_ok.get("shards_spent", 0)) == 10,
		"Corrupted Rift & Shadow Core (10 Shards) unlock cleanly upon clearing echoes_of_the_accord"
	)

	# Verify Shadow Core requires Corrupted Rift defeat for Lugia, Ho-Oh, Dialga
	var lug := GameState.create_creature("lugia", 82)
	var hoh := GameState.create_creature("ho_oh", 82)
	var dia := GameState.create_creature("dialga", 82)
	var pre_toggle := LegendaryFormManager.on_held_item_changed(lug, "shadow_core", "", GameState)
	var blocked_before_defeat := not bool(pre_toggle.get("changed", false)) and str(pre_toggle.get("reason", "")) == "corrupted_rift_boss_not_defeated"
	SideStoryManager.on_battle_concluded({ "enemy_species_id": "shadow_lugia", "rift_tier_id": "corrupted_rift", "is_corrupted_rift": true }, "victory")
	SideStoryManager.on_battle_concluded({ "enemy_species_id": "shadow_ho_oh", "rift_tier_id": "corrupted_rift", "is_corrupted_rift": true }, "victory")
	SideStoryManager.on_battle_concluded({ "enemy_species_id": "primal_dialga", "rift_tier_id": "corrupted_rift", "is_corrupted_rift": true }, "victory")
	var t_lug := LegendaryFormManager.on_held_item_changed(lug, "shadow_core", "", GameState)
	var t_hoh := LegendaryFormManager.on_held_item_changed(hoh, "shadow_core", "", GameState)
	var t_dia := LegendaryFormManager.on_held_item_changed(dia, "shadow_core", "", GameState)
	_chk(
		blocked_before_defeat
		and bool(t_lug.get("changed", false)) and str(lug.get("current_form_id", "")) == "shadow_lugia" and bool(lug.get("is_shadow", false))
		and bool(t_hoh.get("changed", false)) and str(hoh.get("current_form_id", "")) == "shadow_ho_oh" and bool(hoh.get("is_shadow", false))
		and bool(t_dia.get("changed", false)) and str(dia.get("current_form_id", "")) == "primal_dialga" and bool(dia.get("is_shadow", false)),
		"Shadow Core enforces Corrupted Rift defeat gate and toggles Lugia/Ho-Oh/Dialga into Shadow/Primal forms"
	)

	# 6. Crystal Onix static spawn in SparkcragCaverns.tscn + Water Absorb immunity & heal
	var sc_ps := load("res://scenes/landmarks/SparkcragCaverns.tscn") as PackedScene
	var sc := sc_ps.instantiate() as SparkcragCaverns
	sc.auto_trigger_roamer_cutscene = false
	add_child(sc)
	for _fs in range(4):
		await get_tree().process_frame
	var co_enc := sc.trigger_crystal_onix_encounter(false)
	var co_vis := is_instance_valid(sc._crystal_onix_sprite) and sc._crystal_onix_sprite.visible
	sc.queue_free()
	await get_tree().process_frame

	var co_b := ArenaBattler.new()
	co_b.species_id = "crystal_onix"
	co_b.types.assign(["Ice", "Rock"])
	co_b.ability = "water_absorb"
	co_b.max_hp = 200
	co_b.hp = 100
	var wat_atk := ArenaBattler.new()
	wat_atk.species_id = "kyogre"
	wat_atk.types.assign(["Water"])
	wat_atk.sp_atk = 180
	wat_atk.level = 70
	add_child(co_b)
	add_child(wat_atk)
	var surf_mv := MoveDatabase.get_move("surf")
	var ab_hit := AbilityManager.on_before_hit(wat_atk, co_b, surf_mv)
	_chk(
		co_vis and str(co_enc.get("enemy_species_id", "")) == "crystal_onix"
		and bool(ab_hit.get("cancelled", false)) and str(ab_hit.get("reason", "")) == "water_absorb" and co_b.hp == 150,
		"Crystal Onix spawns in SparkcragCaverns (Ice/Rock) & Water Absorb blocks Surf + heals 100 -> %d HP" % co_b.hp
	)
	co_b.queue_free()
	wat_atk.queue_free()

	# 7. _has_valid_ported_sprite() guardrail + Corrupted Rift 5th tab in ChronoRiftUI
	var corr_avail := ChronoRiftManager.get_available_rift_species("corrupted_rift", false)
	var missing_blocked := not ChronoRiftManager.has_valid_ported_sprite("unported_shadow_boss_xyz") and not ChronoRiftManager.has_valid_ported_sprite("unported_fake_gen9_legendary")
	var ui_ps := load("res://ui/ChronoRiftUI.tscn") as PackedScene
	var rui := ui_ps.instantiate() as ChronoRiftUI
	add_child(rui)
	await get_tree().process_frame
	rui.set_tier(4) # 5th tier = CORRUPTED RIFT
	rui.select_species("shadow_lugia")
	for _fr in range(6):
		await get_tree().process_frame
	var rui_flats := _count_stylebox_flats(rui)
	var img_rift := get_viewport().get_texture().get_image()
	if img_rift != null:
		img_rift.save_png(OUT_94B_RIFT)
		print("[CAPTURE 94b] Saved %s (%dx%d)" % [OUT_94B_RIFT, img_rift.get_width(), img_rift.get_height()])
	_chk(
		corr_avail.size() == 3 and missing_blocked and rui.get_visible_entries().size() == 3 and rui_flats == 0,
		"5th Corrupted Rift tier displays 3 ported Lv.85-88 bosses (0 StyleBoxFlat) & blocks unported sprites"
	)
	var sl_ctx := rui.challenge_selected(false)
	rui.queue_free()
	await get_tree().process_frame

	# 8. Live BattleArena vs Shadow Lugia (XD001) Lv.86 -> 94_shadow_lugia_battle.png!
	GameState.pending_battle_context = sl_ctx.duplicate(true)
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	add_child(arena)
	for _fb in range(16):
		await get_tree().process_frame

	var hud_shadow_vis := is_instance_valid(arena.battle_hud) and arena.battle_hud.is_shadow_aura_badge_visible(false)
	var enemy_is_sh := is_instance_valid(arena.enemy_battler) and arena.enemy_battler.is_shadow
	var fighter_has_3d_flames := (
		is_instance_valid(arena.hd2d_stage)
		and not arena.hd2d_stage.enemy_fighters.is_empty()
		and is_instance_valid(arena.hd2d_stage.enemy_fighters[0])
		and arena.hd2d_stage.enemy_fighters[0].find_child("ShadowAuraFlame3D", false, false) != null
	)
	arena._set_log("CORRUPTED RIFT BREACH! Shadow Lugia (XD001) surges with [SHADOW AURA] (+20% DMG / -10% DEF)!")
	await get_tree().create_timer(0.35).timeout
	await get_tree().process_frame

	var img_94 := get_viewport().get_texture().get_image()
	var saved_94 := (img_94 != null and img_94.save_png(OUT_94_BATTLE) == OK)
	if saved_94:
		print("[CAPTURE 94] Saved %s (%dx%d)" % [OUT_94_BATTLE, img_94.get_width(), img_94.get_height()])
	var p_tex := arena._resolve_battler_texture(arena.player_battler)
	var e_tex := arena._resolve_battler_texture(arena.enemy_battler)
	var sprites_real := (
		p_tex != null and p_tex.resource_path.ends_with("armored_mewtwo.png")
		and e_tex != null and e_tex.resource_path.ends_with("shadow_lugia.png")
	)
	var header_fits := arena.is_header_name_fitting(false)
	_chk(
		enemy_is_sh and hud_shadow_vis and fighter_has_3d_flames and sprites_real and header_fits and saved_94,
		"Live Shadow Lugia (XD001) vs Armored Mewtwo battle verified (ported sprites=%s, header_fits=%s, [SHADOW AURA] HUD, 3D flames, capture 94 saved)" % [str(sprites_real), str(header_fits)]
	)
	arena.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("=== VERIFY 94 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
