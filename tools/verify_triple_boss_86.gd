extends Node

## End-to-End Verification & Visual Capture Suite for the 3-Head Triple Fusion Boss
## System & Strict Boss-Defeat Fusion Gate (Captures 86a & 86b).
##
## Run windowed (1152x720) to capture crisp nearest-neighbor screenshots:
##   - _visual_check/86a_triple_boss_3head_hud.png
##   - _visual_check/86b_fuse_crucible_locked_recipe.png

const CAPTURE_86A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/86a_triple_boss_3head_hud.png"
const CAPTURE_86B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/86b_fuse_crucible_locked_recipe.png"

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
	var flats: int = 0
	if node is Control:
		var c := node as Control
		for sb_name in ["panel", "normal", "hover", "pressed", "focus", "disabled", "background", "fill"]:
			if c.has_theme_stylebox_override(sb_name):
				var sb := c.get_theme_stylebox(sb_name)
				if sb is StyleBoxFlat:
					flats += 1
					print("  [StyleBoxFlat] %s -> %s" % [c.get_path(), sb_name])
	for ch in node.get_children():
		flats += _count_stylebox_flats(ch)
	return flats


func _run_all() -> void:
	print("=== VERIFY 86: 3-HEAD TRIPLE FUSION BOSSES & UNLOCK GATE ===")

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(false)
	_chk(bool(bv.get("passed", false)) and int(bv.get("error_count", 1)) == 0,
		"BootValidator passed with 0 errors (%d checks)" % int(bv.get("checks_run", 0)))

	# 2. All 10 Triple Fusion Boss templates + mechanics unit verification
	var ten_ids := TriCoreRegistry.get_all_ten_triple_boss_ids()
	_chk(ten_ids.size() == 10, "All 10 Triple Fusion Bosses registered in TriCoreRegistry")
	var all_templates_ok := true
	for bid in ten_ids:
		var probe := TripleFusionBossController.new()
		if not probe.configure_boss(bid, 80) or probe.heads.size() != 3:
			all_templates_ok = false
		probe.free()
	_chk(all_templates_ok, "All 10 Triple Fusion Bosses configure 3 independent heads cleanly")

	# 2b. Per-head elemental effectiveness, staggered >= 1.8s rotation, Tri-Convergence -> Tri-Break 1.5x,
	#     Head Break, Apex Overdrive (+20% speed), and defeat ONLY when all 3 heads hit 0 HP
	var ctrl := TripleFusionBossController.new()
	add_child(ctrl)
	ctrl.configure_boss("zekyushiram", 82, 900) # Left=Fire, Center=Ice, Right=Electric
	_chk(ctrl.active_target_index == 1 and ctrl.get_active_head_element_type() == "Ice",
		"Initial target lock defaults to Center Head (Kyurem · Ice)")
	_chk(is_equal_approx(ctrl.get_effectiveness_against_head("Fire"), 2.0),
		"Per-head effectiveness: Fire vs Ice Center Head = 2.0x")
	ctrl.cycle_target_head(1)
	_chk(ctrl.active_target_index == 2 and ctrl.get_active_head_element_type() == "Electric"
		and is_equal_approx(ctrl.get_effectiveness_against_head("Ground"), 2.0)
		and is_equal_approx(ctrl.get_effectiveness_against_head("Electric"), 0.5),
		"TAB target switch updates target to Electric Right Head (Ground 2.0x, Electric 0.5x)")
	ctrl.cycle_target_head(1)
	_chk(ctrl.active_target_index == 0 and ctrl.get_active_head_element_type() == "Fire"
		and is_equal_approx(ctrl.get_effectiveness_against_head("Water"), 2.0),
		"TAB target wrap updates target to Fire Left Head (Water 2.0x)")

	# Staggered >= 1.8s cast rotation test
	var cast_times: Array[float] = []
	var sim_t := [0.0]
	ctrl.head_cast_requested.connect(func(_hi: int, _mv: String, _hd: Dictionary) -> void:
		cast_times.append(float(sim_t[0]))
	)
	for _step in range(140): # 14.0s simulation
		sim_t[0] = float(sim_t[0]) + 0.1
		ctrl.tick(0.1, false)
	var min_gap: float = 999.0
	for ci in range(1, cast_times.size()):
		min_gap = minf(min_gap, cast_times[ci] - cast_times[ci - 1])
	_chk(cast_times.size() >= 3 and min_gap >= TripleFusionBossController.MIN_HEAD_CAST_GAP - 0.05,
		"Staggered 3-head attack rotation fired %d casts with min gap %.2fs (>= 1.80s)" % [cast_times.size(), min_gap])

	# Tri-Convergence (18.0s interval -> 1.2s wind-up) + Parry -> 2.5s Tri-Break Stagger (1.5x DMG, paused CDs)
	var tri_started := ctrl.trigger_tri_convergence()
	_chk(tri_started and ctrl.is_winding_tri_convergence
		and is_equal_approx(ctrl.tri_convergence_windup_remaining, 1.2),
		"Tri-Convergence starts crisp 1.2s wind-up")
	ctrl.notify_tri_convergence_countered("parry")
	var cd_before := float(ctrl.heads[0]["cooldown_timer"])
	ctrl.tick(0.8, false)
	var cd_after := float(ctrl.heads[0]["cooldown_timer"])
	var tri_dmg_res := ctrl.apply_damage_to_targeted_head(100)
	_chk(
		ctrl.is_tri_broken
		and is_equal_approx(cd_before, cd_after)
		and int(tri_dmg_res.get("damage", 0)) == 150
		and bool(tri_dmg_res.get("was_tri_broken", false)),
		"Perfect Parry triggers 2.5s Tri-Break Stagger (cooldowns paused + 1.5x damage: 100 -> 150)"
	)
	# Also verify Dodge counter path
	ctrl.tick(2.2, false)
	_chk(not ctrl.is_tri_broken, "Tri-Break Stagger ends cleanly after 2.5s")
	ctrl.trigger_tri_convergence()
	ctrl.notify_tri_convergence_countered("dodge")
	_chk(ctrl.is_tri_broken and is_equal_approx(ctrl.tri_break_timer, 2.5),
		"Dodge counter on Tri-Convergence also triggers 2.5s Tri-Break Stagger")
	ctrl.tick(2.6, false)

	# Head Break -> Apex Overdrive -> Boss Defeated ONLY at 0/3 heads
	var defeated_sig := [false]
	ctrl.boss_defeated.connect(func(_fid: String, _meta: Dictionary) -> void: defeated_sig[0] = true)
	ctrl.select_target_head(0)
	var hb1 := ctrl.apply_damage_to_targeted_head(9999)
	_chk(bool(hb1.get("head_broken", false)) and bool(ctrl.heads[0]["is_broken"])
		and ctrl.get_living_head_count() == 2 and not ctrl.is_apex_overdrive and not ctrl.is_defeated
		and not ctrl.select_target_head(0),
		"Head Break #1 marks Left Head BROKEN, blocks re-targeting it, and keeps boss alive (2 heads left)")

	var hb2 := ctrl.apply_damage_to_targeted_head(9999)
	_chk(bool(hb2.get("head_broken", false)) and bool(hb2.get("apex_overdrive", false))
		and ctrl.get_living_head_count() == 1 and ctrl.is_apex_overdrive
		and is_equal_approx(ctrl.get_attack_speed_multiplier(), 1.20) and not ctrl.is_defeated,
		"Head Break #2 activates Apex Overdrive (+20% attack speed) with 1 head remaining")

	var hb3 := ctrl.apply_damage_to_targeted_head(9999)
	_chk(bool(hb3.get("boss_defeated", false)) and ctrl.get_living_head_count() == 0
		and ctrl.is_defeated and bool(defeated_sig[0]),
		"Boss defeat triggers ONLY when all 3 heads reach 0 HP")
	ctrl.queue_free()

	# 3. Live BattleArena + BossHeadHUD.tscn Verification & Capture 86a
	GameState.reset_for_new_game(false)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	var p1 := GameState.create_creature("pyrodon", 78, "adamant")
	p1["moves"] = ["flamethrower", "earthquake", "dragon_claw", "flare_blitz"]
	var p2 := GameState.create_creature("tidalyx", 76, "modest")
	p2["moves"] = ["hydro_pump", "ice_beam", "surf", "liquidation"]
	GameState.party = [p1, p2]

	var boss_foe := GameState.create_creature("kyurem", 82, "modest")
	boss_foe["display_name"] = "Zekyushiram"
	boss_foe["moves"] = ["blue_flare", "bolt_strike", "glaciate", "primordial_tri_flare"]
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_boss": true,
		"is_legendary": true,
		"is_triple_fusion_boss": true,
		"triple_boss_fusion_id": "zekyushiram",
		"enemy_species_id": "zekyushiram",
		"enemy_level": 82,
		"zone_id": "shrine_frosthearth_kyurem",
		"habitat_id": "epoch_citadel",
		"arena_theme": "obsidian_sanctuary",
		"lighting_preset": "CALDERA_MAGMA",
		"encounter": boss_foe,
		"no_intro": true,
		"skip_intro": true,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	for _f in range(18):
		await get_tree().process_frame

	_chk(is_instance_valid(arena.triple_boss_controller) and arena.triple_boss_controller.is_active(),
		"BattleArena activates TripleFusionBossController for Zekyushiram 3-Head Boss")
	_chk(is_instance_valid(arena.boss_head_hud) and arena.boss_head_hud.visible,
		"BattleArena mounts top-center BossHeadHUD.tscn cleanly")
	var hud_flats := _count_stylebox_flats(arena.boss_head_hud)
	_chk(hud_flats == 0, "BossHeadHUD.tscn enforces 0 StyleBoxFlat (found %d)" % hud_flats)

	# Stage dramatic mid-fight showcase state for 86a capture:
	# - Break Left Head (Reshiram -> cracked-basalt BROKEN overlay!)
	# - Chip Center Head (Kyurem -> 64% HP)
	# - Lock onto Right Head (Zekrom -> 80% HP, amber reticle on HUD & Boss 3D sprite!)
	# - Trigger Tri-Convergence wind-up so converging 3-head elemental beams + alert bar show!
	arena.triple_boss_controller.select_target_head(0)
	arena.triple_boss_controller.apply_damage_to_targeted_head(9999)
	arena.triple_boss_controller.select_target_head(1)
	arena.triple_boss_controller.apply_damage_to_targeted_head(115)
	arena.triple_boss_controller.select_target_head(2)
	arena.triple_boss_controller.apply_damage_to_targeted_head(65)
	arena.triple_boss_controller.trigger_tri_convergence()
	arena.triple_boss_controller.tick(0.45, false)
	if is_instance_valid(arena.enemy_battler):
		arena.enemy_battler.hp = arena.triple_boss_controller.get_total_hp()
		arena.enemy_battler.hp_changed.emit(arena.enemy_battler.hp, arena.enemy_battler.max_hp)
	for _f in range(12):
		await get_tree().process_frame

	get_viewport().get_texture().get_image().save_png(CAPTURE_86A)
	_chk(FileAccess.file_exists(CAPTURE_86A), "Saved capture 86a_triple_boss_3head_hud.png")

	# Verify Accord Fusion Seal Obtained modal + GameState persistence + Trophy Room plaque
	var unlock_res := GameState.mark_triple_boss_defeated("zekyushiram", false)
	var modal_frame := arena.show_triple_boss_unlock_modal(unlock_res)
	await get_tree().process_frame
	var modal_flats := _count_stylebox_flats(modal_frame)
	_chk(
		bool(unlock_res.get("ok", false))
		and GameState.is_triple_fusion_unlocked("zekyushiram")
		and GameState.is_triple_fusion_unlocked("kyurem_original")
		and GameState.is_triple_boss_plaque_mounted("plaque_triple_zekyushiram")
		and str(unlock_res.get("banner_text", "")) == "ACCORD FUSION SEAL OBTAINED — ZEKYUSHIRAM UNLOCKED"
		and modal_flats == 0,
		"Defeating Zekyushiram unlocks recipe + mounts Trophy Room plaque + shows 0-StyleBoxFlat Accord Seal modal"
	)

	# Save / Reload persistence of defeated_triple_bosses & mounted_triple_boss_plaques
	var tmp_save := "user://verify_triple_boss_86_tmp.json"
	var s_ok := GameState.save_game(tmp_save)
	GameState.reset_for_new_game(false)
	_chk(not GameState.is_triple_fusion_unlocked("zekyushiram"),
		"Fresh save state locks Zekyushiram recipe by default")
	var l_ok := GameState.load_game(tmp_save)
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))
	_chk(s_ok and l_ok and GameState.is_triple_fusion_unlocked("zekyushiram")
		and GameState.is_triple_boss_plaque_mounted("plaque_triple_zekyushiram"),
		"defeated_triple_bosses & mounted_triple_boss_plaques persist cleanly across save/load")

	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 4. FuseCrucibleUI.tscn Locked -> Unlocked Transition & Capture 86b
	GameState.reset_for_new_game(false)
	GameState.story_flags[StoryFlags.TRICORE_SPLICER_UNLOCKED] = true
	var b_art := GameState.create_creature("articuno", 76, "modest")
	var b_zap := GameState.create_creature("zapdos", 76, "timid")
	var b_mol := GameState.create_creature("moltres", 76, "timid")
	GameState.party = [b_art, b_zap, b_mol]

	# Clean dark-basalt backdrop for 86b capture
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = 1
	var bg_rect := ColorRect.new()
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.color = Color("#121318")
	bg_layer.add_child(bg_rect)
	add_child(bg_layer)

	var crucible_ps := load("res://ui/FuseCrucibleUI.tscn") as PackedScene
	var crucible := crucible_ps.instantiate() as FuseCruciblePopup
	add_child(crucible)
	for _f in range(6):
		await get_tree().process_frame
	crucible.set_mode("tricore")
	for _f in range(10):
		await get_tree().process_frame

	var crucible_flats := _count_stylebox_flats(crucible)
	var expected_hint := "DEFEAT ZAPMOLCUNO AT SPARKCRAG SKY SPIRE TO UNLOCK"
	var locked_attempt := crucible.confirm_triple_fusion(false)
	_chk(crucible_flats == 0, "FuseCrucibleUI.tscn enforces 0 StyleBoxFlat (found %d)" % crucible_flats)
	_chk(
		crucible.is_current_tricore_locked()
		and crucible.get_current_tricore_lock_hint() == expected_hint
		and not bool(locked_attempt.get("ok", false))
		and bool(locked_attempt.get("locked", false)),
		"FuseCrucibleUI strictly locks Zapmolcuno with padlock & exact hint '%s'" % expected_hint
	)

	get_viewport().get_texture().get_image().save_png(CAPTURE_86B)
	_chk(FileAccess.file_exists(CAPTURE_86B), "Saved capture 86b_fuse_crucible_locked_recipe.png")

	# Defeat Zapmolcuno -> verify instant unlock & successful Tri-Core fusion!
	GameState.mark_triple_boss_defeated("zapmolcuno", false)
	crucible.refresh_recipe_lock_state()
	await get_tree().process_frame
	var unlocked_res := crucible.confirm_triple_fusion(false)
	_chk(
		not crucible.is_current_tricore_locked()
		and bool(unlocked_res.get("ok", false))
		and GameState.party.size() == 1
		and bool((GameState.party[0] as Dictionary).get("is_triple_fused", false)),
		"Defeating Zapmolcuno unlocks FuseCrucibleUI immediately and executes Tri-Core Splice cleanly"
	)

	crucible.queue_free()
	bg_layer.queue_free()
	await get_tree().process_frame

	print("=== VERIFY 86 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
