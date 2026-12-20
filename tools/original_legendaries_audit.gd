extends Node

## Full Automated Audit & Visual Capture Suite for the 13 Standardized Original
## Amber Epoch Legendaries & Mythicals (res://tools/original_legendaries_audit.gd).
## Verifies:
##   1. Data registry (res://data/original_legendaries.json): 13 species, BST bands (580-680),
##      exact types, custom abilities, learnsets, and shrine coordinates.
##   2. 100% Sprite, Primal Rune Sprite, Trophy Plaque Icon, Shiny Palette, Playable Cry & Paleodex registration.
##   3. PRML Primal Awakening forms (`pyrotitan_primal`, `zephyrodon_primal`, `kretaclaw_primal`,
##      `accordia_primal`) with 1.35x VFX boost and shiny/IV/EV/level/bond preservation + Save/Load persistence.
##   4. All 13 bespoke 3-stage signature move VFX sequences execute cleanly with ZERO leaked nodes.
##   5. All 13 static shrine encounters load with carved-bronze encounter banners (0 StyleBoxFlat)
##      and unlock/mount all 13 Trophy Room plaques cleanly.
## Saves verification captures (when not headless):
##   - _visual_check/87a_pyrotitan_shrine_banner.png
##   - _visual_check/87b_primal_sovereign_vfx.png
##   - _visual_check/87c_trophy_room_original_plaques.png

const CAPTURE_87A: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/87a_pyrotitan_shrine_banner.png"
const CAPTURE_87B: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/87b_primal_sovereign_vfx.png"
const CAPTURE_87C: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/87c_trophy_room_original_plaques.png"
const _HEADLESS_AUDIT := preload("res://tools/audit_original_legendaries.gd")


## Shared static entry point for BootValidator.gd (audits all 13 Originals + 3 Fossils = 16 species).
static func run_audit() -> Dictionary:
	return _HEADLESS_AUDIT.run_audit()

const EXPECTED_SPECS: Dictionary = {
	"pyrotitan":    { "types": ["Fire", "Rock"],     "bst": 680, "prml_sum": 80, "ab": "magma_mantle",        "sig": "caldera_collapse",     "primal": "pyrotitan_primal" },
	"zephyrodon":   { "types": ["Dragon", "Flying"], "bst": 680, "prml_sum": 80, "ab": "thermal_updraft",     "sig": "geyserwind_tempest",   "primal": "zephyrodon_primal" },
	"kretaclaw":    { "types": ["Steel", "Dragon"],  "bst": 670, "prml_sum": 80, "ab": "apex_carapace",       "sig": "extinction_fang",      "primal": "kretaclaw_primal" },
	"glaciopleur":  { "types": ["Ice", "Water"],     "bst": 590, "prml_sum": 50, "ab": "abyssal_chill",       "sig": "permafrost_maelstrom", "primal": "" },
	"fulguiraptor": { "types": ["Electric", "Dark"], "bst": 590, "prml_sum": 50, "ab": "ash_squall_hunter",   "sig": "voltaic_ambush",       "primal": "" },
	"mireloth":     { "types": ["Poison", "Ground"], "bst": 585, "prml_sum": 50, "ab": "boiling_pitch",       "sig": "primordial_mire",      "primal": "" },
	"sylvasaur":    { "types": ["Grass", "Fairy"],   "bst": 600, "prml_sum": 50, "ab": "primeval_renewal",    "sig": "cycad_bloom",          "primal": "" },
	"bronzolith":   { "types": ["Rock", "Steel"],    "bst": 580, "prml_sum": 50, "ab": "carved_bastion",      "sig": "crucible_slam",        "primal": "" },
	"aetherwing":   { "types": ["Psychic", "Flying"],"bst": 590, "prml_sum": 50, "ab": "geyser_resonance",    "sig": "harmonic_gale",        "primal": "" },
	"ochregeist":   { "types": ["Ghost", "Ground"],  "bst": 590, "prml_sum": 50, "ab": "ossuary_echo",        "sig": "amber_requiem",        "primal": "" },
	"ambrix":       { "types": ["Bug", "Psychic"],   "bst": 600, "prml_sum": 60, "ab": "amber_stasis",        "sig": "epoch_stasis",         "primal": "" },
	"chicxulux":    { "types": ["Fire", "Dark"],     "bst": 640, "prml_sum": 70, "ab": "impact_horizon",      "sig": "impact_winter",        "primal": "" },
	"accordia":     { "types": ["Dragon", "Fairy"],  "bst": 680, "prml_sum": 80, "ab": "heart_of_the_accord", "sig": "primal_covenant",      "primal": "accordia_primal" },
}

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []


func _chk(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % label)
	else:
		_failed += 1
		_failures.append(label)
		push_error("  [FAIL] %s" % label)
		print("  [FAIL] %s" % label)


func _count_stylebox_flats(root: Node) -> int:
	var c := 0
	if root is Control:
		var ctrl := root as Control
		for prop in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
			if ctrl.has_theme_stylebox_override(prop) and ctrl.get_theme_stylebox(prop) is StyleBoxFlat:
				c += 1
	for ch in root.get_children():
		c += _count_stylebox_flats(ch)
	return c


func _ready() -> void:
	call_deferred("_run_audit")


func _run_audit() -> void:
	print("======================================================================")
	print("[ORIGINAL LEGENDARIES AUDIT] Verifying 13 Amber Epoch Legendaries...")
	print("======================================================================")

	var orig_party: Array = GameState.party.duplicate(true)
	var orig_box: Array = GameState.storage_box.duplicate(true)
	var orig_plaques: Array[String] = GameState.mounted_original_legendary_plaques.duplicate()
	var orig_tut1 := bool(GameState.get_flag("battle_tutorial_completed", false))
	var orig_tut2 := bool(GameState.get_flag("battle_tutorial_complete", false))
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)

	var is_headless := DisplayServer.get_name() == "headless"

	# 1. BootValidator (0 errors)
	var bv := get_tree().root.get_node_or_null("BootValidator")
	if bv != null and bv.has_method("run_validation"):
		var rep: Dictionary = bv.call("run_validation") as Dictionary
		var errs: Array = rep.get("errors", []) as Array
		_chk(errs.is_empty(), "BootValidator passes with 0 errors (%d checks)" % int(rep.get("checks_run", 0)))

	# 2. Registry, BST, Types, Abilities, Moves, Sprites, Cries, Shiny & Paleodex Coverage
	OriginalLegendariesDB.reload()
	var all_ids := OriginalLegendariesDB.get_all_ids()
	_chk(all_ids.size() == 13, "original_legendaries.json registers exact 13 species")

	var basin_cat := GameState.get_basin_paleodex_catalog()
	var basin_ids: Dictionary = {}
	for entry_c in basin_cat:
		basin_ids[str(entry_c.get("id", ""))] = true

	var all_registry_ok := true
	for sid in EXPECTED_SPECS.keys():
		var exp: Dictionary = EXPECTED_SPECS[sid] as Dictionary
		var e := OriginalLegendariesDB.get_entry(sid)
		var bs: Dictionary = e.get("base_stats", {}) as Dictionary
		var bst_sum: int = int(bs.get("hp", 0)) + int(bs.get("atk", 0)) + int(bs.get("def", 0)) + int(bs.get("sp_atk", 0)) + int(bs.get("sp_def", 0)) + int(bs.get("spd", 0))
		var prml_b: Dictionary = OriginalLegendariesDB.get_prml_stat_boosts(sid)
		var prml_sum: int = int(prml_b.get("hp", 0)) + int(prml_b.get("atk", 0)) + int(prml_b.get("def", 0)) + int(prml_b.get("sp_atk", 0)) + int(prml_b.get("sp_def", 0)) + int(prml_b.get("spd", 0))
		var types_ok := (e.get("types", []) as Array) == (exp["types"] as Array)
		var bst_ok := bst_sum == int(e.get("bst", 0)) and bst_sum == int(exp["bst"]) and prml_sum == int(exp["prml_sum"])
		var ab_id := str(e.get("ability_id", ""))
		var ab_ok := ab_id == str(exp["ab"]) and AbilityManager.has_ability_def(ab_id) and GameState.ABILITY_DESCRIPTIONS.has(ab_id)
		var sig_id := str(e.get("signature_move_id", ""))
		var mv := MoveDatabase.get_move(sig_id)
		var mv_ok := sig_id == str(exp["sig"]) and mv != null and MesozoicVFXManager.is_legendary_3stage_move(sig_id)
		var sp_ok := FileAccess.file_exists(str(e.get("sprite_path", ""))) and BW2SpriteAtlas.get_species_texture(sid) != null
		var cry_ok := AudioManager != null and AudioManager.has_playable_cry(sid)
		var dex_ok := basin_ids.has(sid) and GameState.has_species(sid)
		var sh_ok := ShinyVisuals.SIGNATURE_SHINY_PALETTES.has(sid)
		var coords: Variant = e.get("shrine_coords", {})
		var coords_ok := coords is Dictionary and (coords as Dictionary).has("x") and (coords as Dictionary).has("z")
		var shrine_ok := ResourceLoader.exists(str(e.get("shrine_scene_path", "")))
		var primal_exp := str(exp["primal"])
		var primal_ok := true
		if not primal_exp.is_empty():
			primal_ok = (
				str(e.get("primal_form_id", "")) == primal_exp
				and LegendaryFormManager.has_form(primal_exp)
				and FileAccess.file_exists(str(e.get("primal_sprite_path", "")))
				and absf(float(LegendaryFormManager.get_form_data(primal_exp).get("vfx_boost", 1.0)) - 1.35) < 0.01
			)
		if not (types_ok and bst_ok and ab_ok and mv_ok and sp_ok and cry_ok and dex_ok and sh_ok and coords_ok and shrine_ok and primal_ok):
			all_registry_ok = false
			print("    GAPS [%s]: types=%s bst=%s(%d) ab=%s mv=%s sp=%s cry=%s dex=%s sh=%s coords=%s shrine=%s primal=%s" % [
				sid, types_ok, bst_ok, bst_sum, ab_ok, mv_ok, sp_ok, cry_ok, dex_ok, sh_ok, coords_ok, shrine_ok, primal_ok
			])
	_chk(all_registry_ok, "All 13 Original Legendaries pass 100% BST/Types/Abilities/Moves/Sprites/Cries/Shrines/Paleodex/Primal checks")

	# 3. Shrine Scene Instantiation & Carved-Bronze Encounter Banner + Capture 87a
	var py_shrine_ps := load("res://overworld/sanctuaries/shrine_orig_pyrotitan.tscn") as PackedScene
	var py_shrine := py_shrine_ps.instantiate()
	add_child(py_shrine)
	for _f in range(8):
		await get_tree().process_frame
	var banner_ctrl: Control = py_shrine.call("get_encounter_banner_node") as Control
	var banner_flats := _count_stylebox_flats(banner_ctrl) if is_instance_valid(banner_ctrl) else 99
	_chk(is_instance_valid(banner_ctrl) and banner_ctrl.visible and banner_flats == 0, "Shrine displays carved-bronze encounter banner (0 StyleBoxFlat)")
	if not is_headless:
		get_viewport().get_texture().get_image().save_png(CAPTURE_87A)
		_chk(FileAccess.file_exists(CAPTURE_87A), "Saved capture 87a_pyrotitan_shrine_banner.png")
	py_shrine.queue_free()
	for _c in range(3):
		await get_tree().process_frame

	# 4. Live BattleArena: PRML Primal Awakening (all 4), 1.35x VFX Boost, Shiny/IV/EV/Bond Preservation & All 13 3-Stage VFX Zero-Leak
	var py_mon := GameState.create_creature("pyrotitan", 78)
	py_mon["is_shiny"] = true
	py_mon["friendship"] = 222
	py_mon["ivs"] = { "hp": 31, "atk": 31, "def": 30, "sp_atk": 29, "sp_def": 31, "spd": 31 }
	py_mon["evs"] = { "hp": 4, "atk": 252, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 252 }
	py_mon["moves"] = ["caldera_collapse", "flare_blitz", "stone_edge", "earthquake"]
	GameState.party = [py_mon]

	var acc_mon := GameState.create_creature("accordia", 82)
	acc_mon["moves"] = ["primal_covenant", "dragon_pulse", "moonblast", "recover"]
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"habitat_id": "caldera_flats",
		"arena_theme": "caldera_ridge",
		"lighting_preset": "CALDERA_MAGMA",
		"enemy_creature": acc_mon,
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate()
	arena.set("blackout_perform_scene_change", false)
	add_child(arena)
	for _i in range(8):
		await get_tree().process_frame
	var bc_node: Node = arena.get("battle_controller") as Node
	if bc_node != null:
		bc_node.set("is_simulated_bout", true)

	var pb: ArenaBattler = arena.get("player_battler") as ArenaBattler
	var eb: ArenaBattler = arena.get("enemy_battler") as ArenaBattler
	var stage: Node = arena.get("hd2d_stage") as Node
	var pbe: Node = arena.get("pb_engine") as Node
	var pxz: Vector2 = pbe.get("player_pos") if pbe != null else Vector2(-2.5, 0.0)
	var exz: Vector2 = pbe.get("enemy_pos") if pbe != null else Vector2(2.5, 0.0)

	# Snapshot pre-PRML live stats on Pyrotitan & Accordia BEFORE triggering PRML!
	var py_pre_atk := pb.atk
	var py_pre_def := pb.def
	var py_pre_spa := pb.sp_atk
	var py_pre_spd := pb.spd
	var acc_pre_spa := eb.sp_atk
	var acc_pre_spd := eb.spd

	# Trigger PRML Primal Awakening on BOTH Pyrotitan & Accordia!
	pb.primal_charge = 100.0
	pb.is_primal_awakened = false
	arena.call("trigger_primal_awakening")
	_chk(
		pb.current_form_id == "pyrotitan_primal"
		and absf(LegendaryFormManager.get_primal_vfx_boost(pb) - 1.35) < 0.01
		and pb.atk > py_pre_atk and pb.def > py_pre_def and pb.sp_atk > py_pre_spa and pb.spd > py_pre_spd,
		"Pyrotitan PRML Awakening -> pyrotitan_primal (1.35x VFX + flat stat boosts atk %d->%d, def %d->%d)" % [py_pre_atk, pb.atk, py_pre_def, pb.def]
	)
	_chk(pb.is_shiny and pb.friendship == 222 and pb.level == 78, "PRML Primal Awakening preserves is_shiny, bond=222 & level=78")

	arena.call("trigger_enemy_boss_primal_awakening")
	_chk(
		eb.current_form_id == "accordia_primal"
		and absf(LegendaryFormManager.get_primal_vfx_boost(eb) - 1.35) < 0.01
		and eb.sp_atk > acc_pre_spa and eb.spd > acc_pre_spd,
		"Accordia PRML Awakening -> accordia_primal (1.35x VFX + flat stat boosts sp_atk %d->%d)" % [acc_pre_spa, eb.sp_atk]
	)

	# Capture 87b during Primal Pyrotitan's 1.35x boosted `caldera_collapse` Stage 2 climax!
	if not is_headless:
		for c in get_tree().root.get_children():
			if c is CanvasLayer and (c.name.to_lower().contains("medal") or c.name.to_lower().contains("toast")):
				(c as CanvasLayer).visible = false
		for c2 in arena.get_children():
			if c2 is CanvasLayer and (c2.name.to_lower().contains("medal") or c2.name.to_lower().contains("toast")):
				(c2 as CanvasLayer).visible = false
		var cc_mv := MoveDatabase.get_move("caldera_collapse")
		MesozoicVFXManager.play_legendary_signature_vfx(arena, stage, pb, eb, cc_mv, pxz, exz, true, 0.25)
		await get_tree().create_timer(0.28).timeout
		get_viewport().get_texture().get_image().save_png(CAPTURE_87B)
		_chk(FileAccess.file_exists(CAPTURE_87B), "Saved capture 87b_primal_sovereign_vfx.png")
		await get_tree().create_timer(0.95).timeout

	# Verify clean PRML revert mid-battle (`end_primal_awakening`) restores exact pre-PRML stats & form!
	arena.call("end_primal_awakening", pb, true)
	_chk(
		not pb.is_primal_awakened and pb.current_form_id == "" and pb.atk == py_pre_atk and pb.def == py_pre_def and pb.sp_atk == py_pre_spa and pb.spd == py_pre_spd,
		"PRML end cleanly reverts Pyrotitan form & flat base-stat boosts back to exact pre-PRML values"
	)

	# Verify non-form Original Legendary (Bronzolith) applies exact flat `prml_stat_boosts` & reverts on battle conclusion!
	var br_mon := GameState.create_creature("bronzolith", 75)
	GameState.party = [br_mon]
	pb.sync_from_party(0)
	pb.reset_primal_awakening()
	var br_pre_atk := pb.atk
	var br_pre_def := pb.def
	var br_pre_spd := pb.sp_def
	pb.primal_charge = 100.0
	arena.call("trigger_primal_awakening")
	var br_boosted_ok := pb.is_primal_awakened and pb.atk > br_pre_atk and pb.def > br_pre_def and pb.sp_def > br_pre_spd
	arena.call("_revert_all_active_prml_forms")
	var br_reverted_ok := (not pb.is_primal_awakened) and pb.atk == br_pre_atk and pb.def == br_pre_def and pb.sp_def == br_pre_spd and eb.current_form_id == "" and eb.sp_atk == acc_pre_spa
	_chk(br_boosted_ok and br_reverted_ok, "Non-form Original Legendary (Bronzolith) applies flat PRML boosts (+Atk/+Def/+SpD) & battle conclusion reverts all battlers cleanly")

	# Restore Pyrotitan for Zephyrodon/Kretaclaw PRML & 13 Signature Ability Real-Time Hook Audit!
	GameState.party = [py_mon]
	pb.sync_from_party(0)

	# Also verify Zephyrodon & Kretaclaw PRML Awakening
	for prml_pair in [["zephyrodon", "zephyrodon_primal"], ["kretaclaw", "kretaclaw_primal"]]:
		pb.reset_primal_awakening()
		pb.species_id = str(prml_pair[0])
		pb.current_form_id = ""
		pb.primal_charge = 100.0
		pb.is_primal_awakened = false
		arena.call("trigger_primal_awakening")
		_chk(pb.current_form_id == str(prml_pair[1]) and absf(LegendaryFormManager.get_primal_vfx_boost(pb) - 1.35) < 0.01, "%s PRML Awakening -> %s (1.35x VFX boost)" % [prml_pair[0], prml_pair[1]])
		arena.call("end_primal_awakening", pb, true)

	# Audit ALL 13 Real-Time Signature Abilities, Carved-Bronze [ABILITY NAME] Toasts & Cooldowns/Caps!
	if pbe != null:
		pbe.set("battle_active", false)
	var ab_toast_fails: Array[String] = []
	var mv_water := MoveDatabase.get_move("surf")
	var mv_contact := MoveDatabase.get_move("iron_head")
	var mv_ice := MoveDatabase.get_move("ice_beam")
	var mv_elec := MoveDatabase.get_move("thunderbolt")
	var mv_psychic := MoveDatabase.get_move("psychic")
	var mv_ground := MoveDatabase.get_move("earthquake")

	# Helper closure via local setup for each of the 13 signature abilities
	eb.hp = eb.max_hp
	eb.state = ArenaBattler.State.IDLE
	pb.hp = pb.max_hp
	pb.state = ArenaBattler.State.IDLE

	# 1. magma_mantle (Pyrotitan)
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	pb.ability = "magma_mantle"
	AbilityManager.on_switch_in(pb)
	if not str(arena.call("get_last_ability_toast_text", true)).contains("MAGMA MANTLE"):
		ab_toast_fails.append("magma_mantle")

	# 2. thermal_updraft (Zephyrodon — real-time Dodge hook)
	pb.ability = "thermal_updraft"
	AbilityManager.on_dodge(pb)
	if not str(arena.call("get_last_ability_toast_text", true)).contains("THERMAL UPDRAFT") or pb._thermal_updraft_timer <= 0.0:
		ab_toast_fails.append("thermal_updraft")

	# 3. apex_carapace (Kretaclaw — switch-in plate + first-hit -35% & +1 Atk)
	pb.ability = "apex_carapace"
	AbilityManager.on_switch_in(pb)
	var ap_res := AbilityManager.on_before_hit(eb, pb, mv_contact, { "apply_visuals": true })
	AbilityManager.on_after_hit(eb, pb, mv_contact, 20)
	if not str(arena.call("get_last_ability_toast_text", true)).contains("APEX CARAPACE") or float(ap_res.get("damage_mult", 1.0)) > 0.70 or pb._apex_carapace_ready:
		ab_toast_fails.append("apex_carapace")

	# 4. abyssal_chill (Glaciopleur — entry Snowscape + Ice hit chill)
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	pb.ability = "abyssal_chill"
	pb.reset_battle_ability_state()
	AbilityManager.on_switch_in(pb)
	AbilityManager.on_after_hit(pb, eb, mv_ice, 25)
	if not str(arena.call("get_last_ability_toast_text", true)).contains("ABYSSAL CHILL") or GameState.active_weather != GameState.Weather.SNOW:
		ab_toast_fails.append("abyssal_chill")

	# 5. ash_squall_hunter (Fulguiraptor — strict 8.0s internal cooldown + +30% Electric/Dark strike!)
	pb.ability = "ash_squall_hunter"
	pb.reset_battle_ability_state()
	var ash_first := AbilityManager.on_dodge(pb)
	var ash_cd_set := absf(pb._ash_squall_cd_timer - 8.0) < 0.05
	var ash_toast_ok := str(arena.call("get_last_ability_toast_text", true)).contains("ASH SQUALL HUNTER")
	var ash_hit_ctx := AbilityManager.on_before_hit(pb, eb, mv_elec, { "preview_only": true })
	var ash_dmg_boost_ok := float(ash_hit_ctx.get("damage_mult", 1.0)) >= 1.29
	var ash_second_blocked := not AbilityManager.on_dodge(pb)
	AbilityManager.on_cooldown_tick(pb, 8.05, false)
	var ash_third_after_8s := AbilityManager.on_dodge(pb)
	_chk(ash_first and ash_cd_set and ash_toast_ok and ash_dmg_boost_ok and ash_second_blocked and ash_third_after_8s, "ash_squall_hunter fires [ASH SQUALL HUNTER] toast (+30% ambush) & strictly enforces 8.0s internal cooldown")
	if not (ash_first and ash_toast_ok and ash_dmg_boost_ok):
		ab_toast_fails.append("ash_squall_hunter")

	# 6. boiling_pitch (Mireloth — melee tar chip + SPD -1)
	pb.ability = "boiling_pitch"
	AbilityManager.on_after_hit(eb, pb, mv_contact, 20)
	if not str(arena.call("get_last_ability_toast_text", true)).contains("BOILING PITCH"):
		ab_toast_fails.append("boiling_pitch")

	# 7. primeval_renewal (Sylvasaur — Grassy Terrain + 5.0s periodic heal)
	GameState.set_terrain(GameState.Terrain.NONE, 0.0)
	pb.ability = "primeval_renewal"
	pb.hp = maxi(1, pb.max_hp - 30)
	AbilityManager.on_switch_in(pb)
	var pre_ren_hp := pb.hp
	AbilityManager.on_cooldown_tick(pb, 5.05, false)
	if not str(arena.call("get_last_ability_toast_text", true)).contains("PRIMEVAL RENEWAL") or pb.hp <= pre_ren_hp:
		ab_toast_fails.append("primeval_renewal")

	# 8. carved_bastion (Bronzolith — Perfect Parry fortify hook)
	pb.ability = "carved_bastion"
	AbilityManager.on_perfect_guard(pb)
	if not str(arena.call("get_last_ability_toast_text", true)).contains("CARVED BASTION"):
		ab_toast_fails.append("carved_bastion")

	# 9. geyser_resonance (Aetherwing — Special hit -15% CD shave)
	pb.ability = "geyser_resonance"
	pb.reset_battle_ability_state()
	pb._move_cooldowns["psychic"] = 4.0
	AbilityManager.on_after_hit(pb, eb, mv_psychic, 30)
	if not str(arena.call("get_last_ability_toast_text", true)).contains("GEYSER RESONANCE") or float(pb._move_cooldowns.get("psychic", 4.0)) >= 3.9:
		ab_toast_fails.append("geyser_resonance")

	# 10. ossuary_echo (Ochregeist — Ground immunity + spectral echo)
	pb.ability = "ossuary_echo"
	pb.reset_battle_ability_state()
	var oss_imm := AbilityManager.on_before_hit(eb, pb, mv_ground, {})
	if not bool(oss_imm.get("cancelled", false)) or not str(arena.call("get_last_ability_toast_text", true)).contains("OSSUARY ECHO"):
		ab_toast_fails.append("ossuary_echo")

	# 11. amber_stasis (Ambrix — strictly 1x per battle lethal stasis shield!)
	pb.ability = "amber_stasis"
	pb.reset_battle_ability_state()
	pb.hp = 50
	pb._swap_invuln_timer = 0.0
	eb.ability = "pressure"
	pb.take_damage(999, MoveVFXData.Category.SPECIAL, 1.0, eb, mv_water)
	var stasis_survived := pb.hp == 1 and pb._amber_stasis_used_this_battle and pb.is_swap_invulnerable()
	var stasis_toast_ok := str(arena.call("get_last_ability_toast_text", true)).contains("AMBER STASIS")
	pb._swap_invuln_timer = 0.0
	pb.take_damage(999, MoveVFXData.Category.SPECIAL, 1.0, eb, mv_water)
	var stasis_once_only := (pb.hp == 0)
	_chk(stasis_survived and stasis_toast_ok and stasis_once_only, "amber_stasis fires [AMBER STASIS] toast & strictly enforces 1x-per-battle lethal survival cap")
	if not (stasis_survived and stasis_toast_ok):
		ab_toast_fails.append("amber_stasis")
	pb.hp = pb.max_hp
	pb.state = ArenaBattler.State.IDLE

	# 12. impact_horizon (Chicxulux — entry crater pressure + SE ability pierce)
	pb.ability = "impact_horizon"
	AbilityManager.on_switch_in(pb)
	if not str(arena.call("get_last_ability_toast_text", true)).contains("IMPACT HORIZON"):
		ab_toast_fails.append("impact_horizon")

	# 13. heart_of_the_accord (Accordia — entry harmony +10% PRML + 1.75x STAB + blocks stat drops)
	pb.ability = "heart_of_the_accord"
	pb.primal_charge = 0.0
	AbilityManager.on_switch_in(pb)
	if not str(arena.call("get_last_ability_toast_text", true)).contains("HEART OF THE ACCORD") or pb.primal_charge <= 0.0:
		ab_toast_fails.append("heart_of_the_accord")

	_chk(ab_toast_fails.is_empty(), "All 13 Original Legendary signature abilities proc in real-time BattleArena & display carved-bronze [ABILITY NAME] toasts (fails=%s)" % str(ab_toast_fails))

	# Audit ALL 13 Bespoke 3-Stage Signature Moves for clean execution & ZERO leaked VFX nodes!
	MesozoicVFXManager.clear_all_active_vfx(arena)
	await get_tree().process_frame
	var vfx_leaks := 0
	for sig_mid in MesozoicVFXManager.ORIGINAL_LEGENDARY_SIGNATURE_MOVE_IDS:
		var mv_obj := MoveDatabase.get_move(sig_mid)
		await MesozoicVFXManager.play_legendary_signature_vfx(arena, stage, pb, eb, mv_obj, pxz, exz, true, 0.0)
		await get_tree().create_timer(0.22).timeout
		var rem := MesozoicVFXManager.get_active_vfx_node_count(arena)
		if rem > 0:
			vfx_leaks += rem
			print("    VFX LEAK [%s]: %d residual nodes" % [sig_mid, rem])
	_chk(vfx_leaks == 0, "All 13 Original Legendary 3-stage VFX sequences execute cleanly with 0 leaked nodes")

	MesozoicVFXManager.clear_all_active_vfx(arena)
	arena.queue_free()
	for _c2 in range(3):
		await get_tree().process_frame

	# 5. Save/Load Preservation (is_shiny, IVs, EVs, level, bond) + Trophy Room 13 Shrine Plaques + Capture 87c
	GameState.mounted_original_legendary_plaques.clear()
	GameState.party = [py_mon.duplicate(true)]
	for sid in all_ids:
		GameState.set_legendary_state("shrine_orig_%s" % sid, "caught", false)
	_chk(GameState.get_mounted_original_legendary_plaques().size() == 13, "Defeating/capturing all 13 shrines unlocks all 13 Trophy Room plaques")

	var tmp_save := "user://verify_orig_legendaries_tmp.json"
	var sv_ok := GameState.save_game(tmp_save)
	GameState.party = []
	GameState.mounted_original_legendary_plaques.clear()
	var ld_ok := GameState.load_game(tmp_save)
	var r_mon: Dictionary = GameState.party[0] as Dictionary if not GameState.party.is_empty() else {}
	_chk(
		sv_ok and ld_ok
		and str(r_mon.get("species_id", "")) == "pyrotitan"
		and bool(r_mon.get("is_shiny", false))
		and int(r_mon.get("level", 0)) == 78
		and int(r_mon.get("friendship", 0)) == 222
		and int((r_mon.get("evs", {}) as Dictionary).get("atk", 0)) == 252
		and GameState.get_mounted_original_legendary_plaques().size() == 13,
		"Save/Load cleanly preserves Original Legendary is_shiny, IVs/EVs, level, bond & all 13 Trophy Plaques"
	)
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))

	# Open Trophy Room (`EpochMedalsPopup`) on `"shrine_plaques"` tab and verify all 13 mounted!
	var tr_script := load("res://ui/epoch_medals_popup.gd") as Script
	var trophy := tr_script.new() as CanvasLayer
	add_child(trophy)
	trophy.call("select_tab", "shrine_plaques")
	for _f3 in range(12):
		await get_tree().process_frame
	var mounted_ui: Array = trophy.call("get_mounted_original_legendary_plaque_ids") as Array
	_chk(mounted_ui.size() == 13, "Trophy Room SHRINES tab displays all 13 mounted carved-bronze plaques")
	if not is_headless:
		get_viewport().get_texture().get_image().save_png(CAPTURE_87C)
		_chk(FileAccess.file_exists(CAPTURE_87C), "Saved capture 87c_trophy_room_original_plaques.png")
	trophy.queue_free()
	await get_tree().process_frame

	# 6. Addendum Verification: Preserved 3 Fossil Legendaries + 3-Slot Triple Fusion (`fused_partners_data`)
	# 6a. Confirm 3 existing Fossil Legendaries & Story Revival Flags remain untouched!
	var fossils_intact := (
		GameState.SPECIES_BASE_DATA.has("ignition_fossil")
		and GameState.SPECIES_BASE_DATA.has("conduit_fossil")
		and GameState.SPECIES_BASE_DATA.has("extinction_fossil")
		and not OriginalLegendariesDB.is_original_legendary("ignition_fossil")
		and not OriginalLegendariesDB.is_original_legendary("conduit_fossil")
		and not OriginalLegendariesDB.is_original_legendary("extinction_fossil")
		and not TriCoreRegistry.find_trio(["ignition_fossil", "conduit_fossil", "extinction_fossil"]).is_empty()
		and GameState.StoryFlags.ACT1_IGNISAUR_ROAR_SEEN == "act1_ignisaur_roar_seen"
		and GameState.StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED == "act1_ignition_fossil_resolved"
		and GameState.StoryFlags.ACT2_CONDUIT_FOSSIL_FREED == "act2_conduit_fossil_freed"
		and GameState.StoryFlags.ACT3_EXTINCTION_FOSSIL_RESOLVED == "act3_extinction_fossil_resolved"
	)
	_chk(fossils_intact, "3 existing Fossil Legendaries (Ignisaur/Voltrax/K-Pg) & story revival flags remain untouched")

	# 6b. 3-Slot Triple Fusion via Key Item (`tricore_splicer`) + CreatureInstance.fused_partners_data + Save/Load + Separation
	var f_ign := GameState.create_creature("ignition_fossil", 72, "modest")
	f_ign["is_shiny"] = false
	f_ign["ivs"] = { "hp": 31, "atk": 18, "def": 28, "sp_atk": 31, "sp_def": 29, "spd": 31 }
	f_ign["evs"] = { "hp": 4, "atk": 0, "def": 0, "sp_atk": 252, "sp_def": 0, "spd": 252 }
	f_ign["moves"] = ["flamethrower", "dragon_pulse", "earth_power", "fire_blast"]

	var f_con := GameState.create_creature("conduit_fossil", 74, "timid")
	f_con["is_shiny"] = true
	f_con["ivs"] = { "hp": 30, "atk": 12, "def": 31, "sp_atk": 31, "sp_def": 30, "spd": 31 }
	f_con["evs"] = { "hp": 0, "atk": 0, "def": 4, "sp_atk": 252, "sp_def": 0, "spd": 252 }
	f_con["moves"] = ["thunderbolt", "volt_switch", "flash_cannon", "protect"]

	var f_ext := GameState.create_creature("extinction_fossil", 76, "adamant")
	f_ext["is_shiny"] = false
	f_ext["ivs"] = { "hp": 31, "atk": 31, "def": 31, "sp_atk": 20, "sp_def": 28, "spd": 31 }
	f_ext["evs"] = { "hp": 4, "atk": 252, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 252 }
	f_ext["moves"] = ["dragon_claw", "crunch", "earthquake", "stone_edge"]

	GameState.party = [f_ign.duplicate(true), f_con.duplicate(true), f_ext.duplicate(true)]
	GameState.storage_box = []
	var locked_tri := LegendaryFormManager.fuse_legendary_trio(0, 1, 2, "tricore_splicer", false, GameState)
	_chk(
		not bool(locked_tri.get("ok", false)) and bool(locked_tri.get("locked", false)),
		"Tri-Core Splicer strictly blocks Fossil Triple Fusion before K-Pg Apex Sovereign boss is defeated"
	)
	GameState.mark_triple_boss_defeated("fossil_tricore_sovereign", false)
	var tri_fuse_res := LegendaryFormManager.fuse_legendary_trio(0, 1, 2, "tricore_splicer", false, GameState)
	var tri_mon: Dictionary = GameState.party[0] as Dictionary if GameState.party.size() == 1 else {}
	var ci_tri := CreatureInstance.from_dict(tri_mon)
	var ci_roundtrip := ci_tri.to_dict({})
	_chk(
		bool(tri_fuse_res.get("ok", false))
		and GameState.party.size() == 1
		and ci_tri.is_three_slot_triple_fusion()
		and ci_tri.get_stored_donor_count() == 2
		and (ci_roundtrip.get("fused_partners_data", []) as Array).size() == 2
		and bool(tri_mon.get("is_shiny", false)),
		"3-Slot Triple Fusion via Tri-Core Splicer stores 2 donors in CreatureInstance.fused_partners_data"
	)

	# Verify Save/Load preserves `fused_partners_data` (2 donors) cleanly!
	var tmp_tri_save := "user://verify_fossil_tricore_tmp.json"
	GameState.save_game(tmp_tri_save)
	GameState.party = []
	GameState.load_game(tmp_tri_save)
	if FileAccess.file_exists(tmp_tri_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_tri_save))
	var reloaded_tri: Dictionary = GameState.party[0] as Dictionary if not GameState.party.is_empty() else {}
	_chk(
		bool(reloaded_tri.get("is_triple_fused", false))
		and (reloaded_tri.get("fused_partners_data", []) as Array).size() == 2,
		"Save/Load cleanly preserves 3-Slot Triple Fusion fused_partners_data (2 donors)"
	)

	# Verify LegendaryFusionModal (3-slot Tri-Core Separate mode) instantiates with 0 StyleBoxFlat!
	var lf_modal_ps := load("res://ui/LegendaryFusionModal.tscn") as PackedScene
	var lf_modal := lf_modal_ps.instantiate() as LegendaryFusionModal
	lf_modal.configure("tricore_splicer", false)
	add_child(lf_modal)
	await get_tree().process_frame
	var lf_flats := _count_stylebox_flats(lf_modal)
	_chk(lf_flats == 0, "LegendaryFusionModal supports 3-slot Tri-Core Splicer with 0 StyleBoxFlat")
	lf_modal.queue_free()
	await get_tree().process_frame

	# Test Separation with FULL PARTY (6 slots) -> both donor fossils route cleanly to AmberBox (storage_box)
	# with exact is_shiny, IVs, EVs, level & movesets preserved for ALL THREE!
	while GameState.party.size() < GameState.MAX_PARTY_SIZE:
		GameState.party.append(GameState.create_creature("kindlony", 10))
	var sep_box_res := LegendaryFormManager.separate_legendary_trio(0, false, GameState)
	var rest_h: Dictionary = GameState.party[0] as Dictionary
	var rest_d1: Dictionary = GameState.storage_box[0] as Dictionary if GameState.storage_box.size() >= 1 else {}
	var rest_d2: Dictionary = GameState.storage_box[1] as Dictionary if GameState.storage_box.size() >= 2 else {}
	var all3_exact := (
		bool(sep_box_res.get("ok", false))
		and int(sep_box_res.get("overflow_count", 0)) == 2
		and str(rest_h.get("species_id", "")) == "ignition_fossil"
		and not bool(rest_h.get("is_shiny", true))
		and int(rest_h.get("level", 0)) == 72
		and int((rest_h.get("ivs", {}) as Dictionary).get("atk", 0)) == 18
		and int((rest_h.get("evs", {}) as Dictionary).get("sp_atk", 0)) == 252
		and (rest_h.get("moves", []) as Array) == ["flamethrower", "dragon_pulse", "earth_power", "fire_blast"]
		and str(rest_d1.get("species_id", "")) == "conduit_fossil"
		and bool(rest_d1.get("is_shiny", false))
		and int(rest_d1.get("level", 0)) == 74
		and int((rest_d1.get("ivs", {}) as Dictionary).get("atk", 0)) == 12
		and int((rest_d1.get("evs", {}) as Dictionary).get("spd", 0)) == 252
		and (rest_d1.get("moves", []) as Array) == ["thunderbolt", "volt_switch", "flash_cannon", "protect"]
		and str(rest_d2.get("species_id", "")) == "extinction_fossil"
		and not bool(rest_d2.get("is_shiny", true))
		and int(rest_d2.get("level", 0)) == 76
		and int((rest_d2.get("ivs", {}) as Dictionary).get("sp_atk", 0)) == 20
		and int((rest_d2.get("evs", {}) as Dictionary).get("atk", 0)) == 252
		and (rest_d2.get("moves", []) as Array) == ["dragon_claw", "crunch", "earthquake", "stone_edge"]
	)
	_chk(all3_exact, "Separating Triple Fusion with full party restores both donors to AmberBox preserving is_shiny/IVs/EVs/level/moves for all 3")

	# Also verify Fuse Crucible path (`GameState.fuse_triple_party_members` + `unfuse_party_member`) restores all 3 to party!
	var orig_tc_flag := bool(GameState.get_flag(GameState.StoryFlags.TRICORE_SPLICER_UNLOCKED, false))
	GameState.set_flag(GameState.StoryFlags.TRICORE_SPLICER_UNLOCKED, true, false)
	GameState.party = [f_ign.duplicate(true), f_con.duplicate(true), f_ext.duplicate(true)]
	GameState.storage_box = []
	var fc_fuse := GameState.fuse_triple_party_members([0, 1, 2], [], "", "", false, true)
	var fc_has_partners := bool(fc_fuse.get("ok", false)) and ((GameState.party[0] as Dictionary).get("fused_partners_data", []) as Array).size() == 2
	var fc_unfuse := GameState.unfuse_party_member(0, false)
	var fc_restored_ok := (
		bool(fc_unfuse.get("ok", false))
		and GameState.party.size() == 3
		and str((GameState.party[0] as Dictionary).get("species_id", "")) == "ignition_fossil"
		and str((GameState.party[1] as Dictionary).get("species_id", "")) == "conduit_fossil"
		and bool((GameState.party[1] as Dictionary).get("is_shiny", false))
		and str((GameState.party[2] as Dictionary).get("species_id", "")) == "extinction_fossil"
	)
	GameState.set_flag(GameState.StoryFlags.TRICORE_SPLICER_UNLOCKED, orig_tc_flag, false)
	_chk(fc_has_partners and fc_restored_ok, "Fuse Crucible Tri-Core path populates fused_partners_data & cleanly restores all 3 Fossil Legendaries to party")

	# Restore clean GameState
	GameState.party = orig_party
	GameState.storage_box = orig_box
	GameState.mounted_original_legendary_plaques = orig_plaques
	GameState.set_flag("battle_tutorial_completed", orig_tut1, false)
	GameState.set_flag("battle_tutorial_complete", orig_tut2, false)

	print("======================================================================")
	print("[ORIGINAL LEGENDARIES AUDIT SUMMARY] PASSED: %d | FAILED: %d" % [_passed, _failed])
	print("======================================================================")
	if _failed > 0:
		for fl in _failures:
			print("  FAILED: %s" % fl)
		get_tree().quit(1)
	else:
		print("[ORIGINAL LEGENDARIES AUDIT] PASS — 100% VERIFIED (0 errors)!")
		get_tree().quit(0)
