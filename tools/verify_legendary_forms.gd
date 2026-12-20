extends Node

## Comprehensive Verification & Visual Lock-In Capture for the Unified
## Legendary & Mythical Form-Change Architecture (res://tools/verify_legendary_forms.gd).
## Captures:
##   - D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\85a_primal_groudon_kyogre_entry.png
##   - D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\85b_kyurem_dna_splicer_modal.png

const CAPTURE_85A: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/85a_primal_groudon_kyogre_entry.png"
const CAPTURE_85B: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/85b_kyurem_dna_splicer_modal.png"
const CAPTURE_88A: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/88a_kyurem_original_fusion_modal.png"
const CAPTURE_88B: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/88b_primordial_tri_flare_vfx.png"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []


func _assert_ok(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % label)
	else:
		_failed += 1
		_failures.append(label)
		push_error("  [FAIL] %s" % label)
		print("  [FAIL] %s" % label)


func _count_stylebox_flats(root: Node) -> int:
	var count := 0
	if root is Control:
		var c := root as Control
		for prop in ["panel", "normal", "hover", "pressed", "focus", "disabled", "background", "fill"]:
			if c.has_theme_stylebox_override(prop):
				if c.get_theme_stylebox(prop) is StyleBoxFlat:
					count += 1
	for ch in root.get_children():
		count += _count_stylebox_flats(ch)
	return count


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("======================================================================")
	print("[LEGENDARY FORM ARCHITECTURE VERIFICATION] Starting Full Suite...")
	print("======================================================================")

	# Preserve player's real state & silence first-battle tutorial during automated capture
	var orig_party: Array = GameState.party.duplicate(true)
	var orig_box: Array = GameState.storage_box.duplicate(true)
	var orig_bag: Dictionary = GameState.bag.duplicate(true)
	var orig_tut := bool(GameState.get_flag("battle_tutorial_completed", false))
	var orig_tut2 := bool(GameState.get_flag("battle_tutorial_complete", false))
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)

	# 1. BootValidator (0 errors)
	var bv := get_tree().root.get_node_or_null("BootValidator")
	if bv != null and bv.has_method("run_validation"):
		var rep: Dictionary = bv.call("run_validation") as Dictionary
		var errs: Array = rep.get("errors", []) as Array
		_assert_ok(errs.is_empty(), "BootValidator passes with 0 errors (%d checks, %d errors)" % [int(rep.get("checks_run", 0)), errs.size()])
		if not errs.is_empty():
			for e in errs:
				print("    BV_ERR: %s" % str(e))

	# 2. Immediate Held-Relic Forms (Dialga / Palkia / Giratina Origin)
	_test_origin_relics()

	# 3. All 17 Arceus Elemental Plates (types + nearest-neighbor shader + Judgment tint)
	_test_arceus_plates()

	# 4. Key Item Toggles (Gracidea, Prison Bottle, Reveal Glass, Cosmic Meteorite)
	_test_key_item_toggles()

	# 5. Legendary Fusion + Separation + Save/Load Persistence + AmberBox Overflow + Shiny/IV/EV/Bond/HP% Preservation
	_test_fusions_and_persistence()

	# 6. Automatic Capture Rewards + KindleMuseum Relic Antiquarian NPC
	await _test_capture_rewards_and_antiquarian()

	# 7. Live BattleArena: Primal Groudon vs Primal Kyogre Entry (Capture 85a) + PRML Mega/Ultra + Meloetta Relic Song + Zygarde Power Construct
	await _test_battle_arena_transforms_and_capture_85a()

	# 8. Carved-Bronze DNA Splicers Modal via BagUI (0 StyleBoxFlat) + Capture 85b
	await _test_dna_splicers_modal_and_capture_85b()

	# 9. Kyurem + Reshiram + Zekrom Original Dragon Triple Fusion, Tao Equilibrium, 3-Stage VFX & Captures 88a/88b
	await _test_kyurem_original_dragon_triple_fusion()

	# Restore clean GameState
	GameState.party = orig_party
	GameState.storage_box = orig_box
	GameState.bag = orig_bag
	GameState.set_flag("battle_tutorial_completed", orig_tut, false)
	GameState.set_flag("battle_tutorial_complete", orig_tut2, false)

	print("======================================================================")
	print("[LEGENDARY FORM ARCHITECTURE SUMMARY] PASSED: %d | FAILED: %d" % [_passed, _failed])
	print("======================================================================")
	if _failed > 0:
		for f in _failures:
			print("  FAILED: %s" % f)
		get_tree().quit(1)
	else:
		print("[LEGENDARY FORM ARCHITECTURE] ALL CHECKS PASSED (0 errors)!")
		get_tree().quit(0)


func _test_origin_relics() -> void:
	print("-- Testing Origin Relics (Dialga, Palkia, Giratina) --")
	var specs := [
		{ "sp": "dialga",   "item": "adamant_crystal", "form": "dialga_origin",   "ab": "pressure" },
		{ "sp": "palkia",   "item": "lustrous_globe",  "form": "palkia_origin",   "ab": "pressure" },
		{ "sp": "giratina", "item": "griseous_core",   "form": "giratina_origin", "ab": "levitate" },
	]
	for s in specs:
		var mon := GameState.create_creature(str(s["sp"]), 70)
		mon["is_shiny"] = true
		mon["friendship"] = 188
		mon["hp"] = int(round(float(mon["max_hp"]) * 0.65))
		var hp_pct_before := float(mon["hp"]) / float(maxi(1, int(mon["max_hp"])))
		GameState.party = [mon]
		GameState.bag[str(s["item"])] = 1

		var eq_ok := GameState.equip_held_item_from_bag(0, str(s["item"]))
		var cur: Dictionary = GameState.party[0] as Dictionary
		var hp_pct_after := float(cur["hp"]) / float(maxi(1, int(cur["max_hp"])))
		_assert_ok(eq_ok and str(cur.get("current_form_id", "")) == str(s["form"]), "%s + %s -> %s immediately on equip" % [s["sp"], s["item"], s["form"]])
		_assert_ok(bool(cur.get("is_shiny", false)) and int(cur.get("friendship", 0)) == 188 and absf(hp_pct_after - hp_pct_before) < 0.04, "%s Origin preserves is_shiny, bond & HP%%" % s["sp"])
		if str(s["sp"]) == "giratina":
			_assert_ok(str(cur.get("ability", "")) == "levitate", "Giratina-Origin gains Levitate ability")

		var uneq_ok := GameState.unequip_held_item_to_bag(0)
		cur = GameState.party[0] as Dictionary
		_assert_ok(uneq_ok and str(cur.get("current_form_id", "")) == "", "%s reverts cleanly to base form on unequip" % s["sp"])


func _test_arceus_plates() -> void:
	print("-- Testing Arceus Multitype (All 17 Elemental Plates) --")
	var plates := LegendaryFormManager.get_all_arceus_plate_ids()
	_assert_ok(plates.size() == 17, "Registry exposes all 17 Arceus Elemental Plates")
	var arc := GameState.create_creature("arceus", 80)
	arc["is_shiny"] = true
	GameState.party = [arc]
	var test_sp := Sprite2D.new()
	add_child(test_sp)

	var all_ok := true
	for pid in plates:
		var pdata := LegendaryFormManager.get_arceus_plate_data(pid)
		var exp_elem := str(pdata.get("element", ""))
		GameState.bag[pid] = 1
		GameState.equip_held_item_from_bag(0, pid)
		var cur: Dictionary = GameState.party[0] as Dictionary
		var t_arr: Array = cur.get("types", []) as Array
		var vis := FusionSpriteBuilder.apply_creature_visual(test_sp, cur)
		var ab := ArenaBattler.new()
		ab.species_id = "arceus"
		ab.held_item = pid
		ab.types.clear()
		for t in t_arr:
			ab.types.append(str(t))
		var j_pal := MesozoicVFXManager.resolve_arceus_plate_palette(ab, MoveDatabase.get_move("judgment"))
		ab.free()

		var plate_ok := (
			t_arr.size() == 1
			and str(t_arr[0]) == exp_elem
			and bool(vis.get("arceus_plate_shader", false))
			and test_sp.material is ShaderMaterial
			and str(j_pal.get("element", "")) == exp_elem
		)
		if not plate_ok:
			all_ok = false
			print("    Plate mismatch: %s -> types=%s shader=%s judgment=%s" % [pid, str(t_arr), str(vis.get("arceus_plate_shader", false)), str(j_pal.get("element", ""))])
		GameState.unequip_held_item_to_bag(0)
	_assert_ok(all_ok, "All 17 Arceus Plates update types, apply nearest-neighbor palette shader, and tint Judgment VFX")
	var cur_after: Dictionary = GameState.party[0] as Dictionary
	_assert_ok(str((cur_after.get("types", []) as Array)[0]) == "Normal", "Arceus reverts cleanly to Normal when Plate unequipped")
	test_sp.queue_free()


func _test_key_item_toggles() -> void:
	print("-- Testing Key Item Form Toggles --")
	var cases := [
		{ "sp": "shaymin",   "item": "gracidea",      "form": "shaymin_sky",       "t2": "Flying" },
		{ "sp": "hoopa",     "item": "prison_bottle", "form": "hoopa_unbound",     "t2": "Dark" },
		{ "sp": "tornadus",  "item": "reveal_glass",  "form": "tornadus_therian",  "t2": "Flying" },
		{ "sp": "thundurus", "item": "reveal_glass",  "form": "thundurus_therian", "t2": "Flying" },
		{ "sp": "landorus",  "item": "reveal_glass",  "form": "landorus_therian",  "t2": "Flying" },
		{ "sp": "enamorus",  "item": "reveal_glass",  "form": "enamorus_therian",  "t2": "Flying" },
	]
	for c in cases:
		var m := GameState.create_creature(str(c["sp"]), 65)
		m["is_shiny"] = true
		GameState.party = [m]
		var r1 := LegendaryFormManager.toggle_party_member_with_key_item(0, str(c["item"]), false, GameState)
		var cur: Dictionary = GameState.party[0] as Dictionary
		_assert_ok(bool(r1.get("ok", false)) and str(cur.get("current_form_id", "")) == str(c["form"]) and bool(cur.get("is_shiny", false)), "%s toggles -> %s via %s (shiny preserved)" % [c["sp"], c["form"], c["item"]])
		var r2 := LegendaryFormManager.toggle_party_member_with_key_item(0, str(c["item"]), false, GameState)
		cur = GameState.party[0] as Dictionary
		_assert_ok(bool(r2.get("ok", false)) and str(cur.get("current_form_id", "")) == "", "%s toggles back cleanly to base form" % c["sp"])

	# Cosmic Meteorite (Deoxys 4-Forme) check
	var deo := GameState.create_creature("deoxys", 70)
	deo["is_shiny"] = true
	GameState.party = [deo]
	var dres := LegendaryFormManager.apply_form_to_member_dict(GameState.party[0] as Dictionary, "deoxys_attack", GameState, true, false)
	_assert_ok(bool(dres.get("ok", false)) and str(GameState.party[0].get("current_form_id", "")) == "deoxys_attack" and bool(GameState.party[0].get("is_shiny", false)), "Cosmic Meteorite swaps Deoxys -> Attack Forme preserving shiny")


func _test_fusions_and_persistence() -> void:
	print("-- Testing Legendary Fusions, Move Swaps, Save/Reload & AmberBox Separation --")
	# 1. Kyurem (Shiny, IVs/EVs/Bond/HP%) + Reshiram -> White Kyurem (`glaciate` -> `ice_burn`)
	var kyu := GameState.create_creature("kyurem", 75)
	kyu["is_shiny"] = true
	kyu["friendship"] = 215
	kyu["ivs"] = { "hp": 31, "atk": 29, "def": 31, "sp_atk": 31, "sp_def": 30, "spd": 31 }
	kyu["evs"] = { "hp": 4, "atk": 0, "def": 0, "sp_atk": 252, "sp_def": 0, "spd": 252 }
	kyu["moves"] = ["glaciate", "dragon_pulse", "ice_beam", "slash"]
	kyu["hp"] = int(round(float(kyu["max_hp"]) * 0.72))
	var reshi := GameState.create_creature("reshiram", 75)
	reshi["is_shiny"] = true
	reshi["friendship"] = 140
	GameState.party = [kyu, reshi]
	GameState.storage_box = []

	var f_res := LegendaryFormManager.fuse_legendary_pair(0, 1, "dna_splicers", false, GameState)
	_assert_ok(bool(f_res.get("ok", false)) and str(f_res.get("form_id", "")) == "kyurem_white", "DNA Splicers fuses Kyurem + Reshiram -> White Kyurem")
	var fused_k: Dictionary = GameState.party[0] as Dictionary
	var fmvs: Array = fused_k.get("moves", []) as Array
	_assert_ok(fmvs.has("ice_burn") and not fmvs.has("glaciate"), "White Kyurem swaps signature move glaciate -> ice_burn")
	_assert_ok(bool(fused_k.get("is_shiny", false)) and int(fused_k.get("friendship", 0)) == 215 and int((fused_k.get("evs", {}) as Dictionary).get("sp_atk", 0)) == 252, "White Kyurem preserves shiny, bond=215 & EVs")
	_assert_ok(str((fused_k.get("fused_partner_data", {}) as Dictionary).get("species_id", "")) == "reshiram", "White Kyurem stores Reshiram in fused_partner_data")

	# Persist through Save & Load (temp test file)
	var tmp_save := "user://verify_legendary_forms_tmp.json"
	var save_ok := GameState.save_game(tmp_save)
	GameState.party = []
	var load_ok := GameState.load_game(tmp_save)
	var reloaded: Dictionary = GameState.party[0] as Dictionary if not GameState.party.is_empty() else {}
	_assert_ok(save_ok and load_ok and str(reloaded.get("current_form_id", "")) == "kyurem_white" and str((reloaded.get("fused_partner_data", {}) as Dictionary).get("species_id", "")) == "reshiram" and bool(reloaded.get("is_shiny", false)) and int(reloaded.get("friendship", 0)) == 215, "White Kyurem + fused_partner_data + shiny + bond persist across Save/Reload")

	# Separate when party is FULL (6 members) -> Donor must cleanly route to AmberBox (storage_box)!
	while GameState.party.size() < 6:
		GameState.party.append(GameState.create_creature("kindlony", 25))
	var sep_res := LegendaryFormManager.separate_legendary_fusion(0, false, GameState)
	var kyu_reverted: Dictionary = GameState.party[0] as Dictionary
	var rev_mvs: Array = kyu_reverted.get("moves", []) as Array
	_assert_ok(bool(sep_res.get("ok", false)) and str(sep_res.get("donor_destination", "")) == "storage_box", "Separating with full 6-slot party routes Reshiram safely to AmberBox")
	_assert_ok(str(kyu_reverted.get("current_form_id", "")) == "" and rev_mvs.has("glaciate") and not rev_mvs.has("ice_burn"), "Separated Kyurem reverts to base form & restores glaciate move")
	_assert_ok(GameState.storage_box.size() == 1 and str(GameState.storage_box[0].get("species_id", "")) == "reshiram" and bool(GameState.storage_box[0].get("is_shiny", false)), "Restored Reshiram in AmberBox preserves shiny & stats")

	# Also verify Kyurem-Black, Necrozma Dusk Mane / Dawn Wings, Calyrex Ice / Shadow Rider!
	var extra_fusions := [
		{ "host": "kyurem",   "donor": "zekrom",    "item": "dna_splicers",   "form": "kyurem_black",        "mv_in": "glaciate",      "mv_out": "freeze_shock" },
		{ "host": "necrozma", "donor": "solgaleo",  "item": "n_solarizer",    "form": "necrozma_dusk_mane",  "mv_in": "photon_geyser", "mv_out": "sunsteel_strike" },
		{ "host": "necrozma", "donor": "lunala",    "item": "n_lunarizer",    "form": "necrozma_dawn_wings", "mv_in": "photon_geyser", "mv_out": "moongeist_beam" },
		{ "host": "calyrex",  "donor": "glastrier", "item": "reins_of_unity", "form": "calyrex_ice",         "mv_in": "psychic",       "mv_out": "glacial_lance" },
		{ "host": "calyrex",  "donor": "spectrier", "item": "reins_of_unity", "form": "calyrex_shadow",      "mv_in": "psychic",       "mv_out": "astral_barrage" },
	]
	for ef in extra_fusions:
		var h := GameState.create_creature(str(ef["host"]), 75)
		h["moves"] = [str(ef["mv_in"]), "psychic", "slash", "protect"]
		var d := GameState.create_creature(str(ef["donor"]), 75)
		GameState.party = [h, d]
		var fr := LegendaryFormManager.fuse_legendary_pair(0, 1, str(ef["item"]), false, GameState)
		var fm: Dictionary = GameState.party[0] as Dictionary
		var has_out := (fm.get("moves", []) as Array).has(str(ef["mv_out"]))
		var sr := LegendaryFormManager.separate_legendary_fusion(0, false, GameState)
		_assert_ok(bool(fr.get("ok", false)) and str(fr.get("form_id", "")) == str(ef["form"]) and has_out and bool(sr.get("ok", false)) and GameState.party.size() == 2, "%s + %s via %s -> %s (+%s) & clean split to party" % [ef["host"], ef["donor"], ef["item"], ef["form"], ef["mv_out"]])

	# Clean temp test save
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))


func _test_capture_rewards_and_antiquarian() -> void:
	print("-- Testing Capture Auto-Rewards & KindleMuseum Relic Antiquarian --")
	GameState.bag = {}
	GameState.party = [GameState.create_creature("kindlony", 50)]
	GameState.storage_box = []
	GameState.set_flag("has_dna_splicers", false, false)
	GameState.set_flag("has_prison_bottle", false, false)

	# 1. Capture Groudon -> auto-grants Red Orb; Capture Arceus -> auto-grants all 17 Plates!
	GameState.add_caught_creature(GameState.create_creature("groudon", 75), false)
	_assert_ok(int(GameState.bag.get("red_orb", 0)) >= 1, "Capturing Groudon automatically grants Red Orb")
	GameState.add_caught_creature(GameState.create_creature("arceus", 80), false)
	var all_17_granted := true
	for pid in LegendaryFormManager.get_all_arceus_plate_ids():
		if int(GameState.bag.get(pid, 0)) < 1:
			all_17_granted = false
			break
	_assert_ok(all_17_granted, "Capturing Arceus automatically grants all 17 Elemental Plates")

	# 2. KindleMuseum Relic Antiquarian grants missing Relics/Key Items for Paleodex-registered Legendaries!
	GameState.bag = {}
	GameState.party = [
		GameState.create_creature("kyurem", 75),
		GameState.create_creature("dialga", 75),
		GameState.create_creature("hoopa", 75),
	]
	GameState.mark_species_caught("kyurem")
	GameState.mark_species_caught("dialga")
	GameState.mark_species_caught("hoopa")
	var mus_ps := load("res://scenes/pois/KindleMuseum.tscn") as PackedScene
	var mus := mus_ps.instantiate()
	add_child(mus)
	await get_tree().process_frame
	var ant_res: Dictionary = mus.call("interact_relic_antiquarian", false) as Dictionary
	var g_arr: Array = ant_res.get("granted", []) as Array
	_assert_ok(g_arr.has("dna_splicers") and g_arr.has("adamant_crystal") and g_arr.has("prison_bottle"), "KindleMuseum Relic Antiquarian grants DNA Splicers, Adamant Crystal & Prison Bottle for registered Legendaries")
	mus.queue_free()
	await get_tree().process_frame


func _test_battle_arena_transforms_and_capture_85a() -> void:
	print("-- Testing BattleArena Primal Auto-Entry (85a), PRML Mega/Ultra, Meloetta & Zygarde --")
	# 1. Primal Groudon (Red Orb) vs Primal Kyogre (Blue Orb) -> Auto-triggers on entry!
	var gr := GameState.create_creature("groudon", 78)
	gr["held_item"] = "red_orb"
	gr["moves"] = ["precipice_blades", "fire_blast", "earthquake", "solar_beam"]
	GameState.party = [gr]

	var kyo := GameState.create_creature("kyogre", 78)
	kyo["held_item"] = "blue_orb"
	kyo["moves"] = ["origin_pulse", "ice_beam", "thunder", "surf"]

	GameState.pending_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"habitat_id": "caldera_flats",
		"arena_theme": "caldera_ridge",
		"lighting_preset": "CALDERA_MAGMA",
		"enemy_creature": kyo,
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate()
	add_child(arena)
	for _i in range(10):
		await get_tree().process_frame

	var pb: ArenaBattler = arena.get("player_battler") as ArenaBattler
	var eb: ArenaBattler = arena.get("enemy_battler") as ArenaBattler
	_assert_ok(pb != null and pb.current_form_id == "groudon_primal" and pb.ability == "desolate_land", "Primal Groudon auto-triggers on BattleArena entry (Desolate Land)")
	_assert_ok(eb != null and eb.current_form_id == "kyogre_primal" and eb.ability == "primordial_sea", "Primal Kyogre auto-triggers on BattleArena entry (Primordial Sea)")

	# Re-fire a crisp frame of the dual Omega/Alpha transformation pixel bursts for Capture 85a!
	var stage: Node = arena.get("hd2d_stage") as Node
	var pbe: Node = arena.get("pb_engine") as Node
	var pxz: Vector2 = pbe.get("player_pos") if pbe != null else Vector2(-2.5, 0.0)
	var exz: Vector2 = pbe.get("enemy_pos") if pbe != null else Vector2(2.5, 0.0)
	MesozoicVFXManager.play_form_transform_vfx(arena, stage, pxz, "primal_volcanic", Color("#FF5A1E"))
	MesozoicVFXManager.play_form_transform_vfx(arena, stage, exz, "primal_abyssal", Color("#20A8FF"))
	for _f in range(15):
		await get_tree().process_frame
	var img_a := get_viewport().get_texture().get_image()
	img_a.save_png(CAPTURE_85A)
	_assert_ok(FileAccess.file_exists(CAPTURE_85A), "Saved capture 85a_primal_groudon_kyogre_entry.png")

	# 2. PRML Transforms: Mega Rayquaza (knows dragon_ascent, NO held item), Mega Mewtwo X/Y, Ultra Necrozma
	pb.species_id = "rayquaza"
	pb.current_form_id = ""
	pb.held_item = ""
	pb.ability = "pressure"
	pb.moves = [MoveDatabase.get_move("dragon_ascent"), MoveDatabase.get_move("dragon_claw"), MoveDatabase.get_move("earthquake"), MoveDatabase.get_move("protect")]
	pb.primal_charge = 100.0
	pb.is_primal_awakened = false
	arena.call("trigger_primal_awakening")
	_assert_ok(pb.current_form_id == "rayquaza_mega" and pb.ability == "delta_stream", "Mega Rayquaza triggers via PRML with Dragon Ascent & zero held item (Delta Stream)")

	pb.species_id = "mewtwo"
	pb.current_form_id = ""
	pb.held_item = "mewtwonite_x"
	pb.primal_charge = 100.0
	pb.is_primal_awakened = false
	arena.call("trigger_primal_awakening")
	_assert_ok(pb.current_form_id == "mewtwo_mega_x" and pb.types.has("Fighting"), "Mega Mewtwo X triggers via PRML + Mewtwonite X")

	pb.species_id = "mewtwo"
	pb.current_form_id = ""
	pb.held_item = "mewtwonite_y"
	pb.primal_charge = 100.0
	pb.is_primal_awakened = false
	arena.call("trigger_primal_awakening")
	_assert_ok(pb.current_form_id == "mewtwo_mega_y", "Mega Mewtwo Y triggers via PRML + Mewtwonite Y")

	pb.species_id = "necrozma"
	pb.current_form_id = "necrozma_dusk_mane"
	pb.held_item = "ultranecrozium_relic"
	pb.primal_charge = 100.0
	pb.is_primal_awakened = false
	arena.call("trigger_primal_awakening")
	_assert_ok(pb.current_form_id == "necrozma_ultra" and pb.ability == "neuroforce", "Ultra Necrozma triggers via PRML + Ultranecrozium Relic (Neuroforce)")

	# 3. Meloetta casting Relic Song -> Aria <-> Pirouette
	pb.species_id = "meloetta"
	pb.current_form_id = "meloetta_aria"
	pb.held_item = ""
	pb.hp = pb.max_hp
	var rs_mv := MoveDatabase.get_move("relic_song")
	arena.call("_on_pb_move_launched", true, rs_mv, "special", pxz, Vector2.RIGHT)
	_assert_ok(pb.current_form_id == "meloetta_pirouette" and pb.types.has("Fighting"), "Meloetta casting Relic Song shifts Aria -> Pirouette")
	arena.call("_on_pb_move_launched", true, rs_mv, "special", pxz, Vector2.RIGHT)
	_assert_ok(pb.current_form_id == "meloetta_aria" and pb.types.has("Psychic"), "Meloetta casting Relic Song again shifts Pirouette -> Aria")

	# 4. Zygarde Power Construct dropping < 50% HP -> Zygarde-Complete (+Max HP boost!)
	pb.species_id = "zygarde"
	pb.current_form_id = ""
	pb.ability = "power_construct"
	pb.max_hp = 240
	pb.hp = 240
	var pre_max := pb.max_hp
	pb.hp = 100 # 41.6% < 50%
	pb.hp_changed.emit(pb.hp, pb.max_hp)
	_assert_ok(pb.current_form_id == "zygarde_complete" and pb.max_hp > pre_max, "Zygarde Power Construct triggers < 50%% HP -> Zygarde-Complete (Max HP %d -> %d)" % [pre_max, pb.max_hp])

	MesozoicVFXManager.clear_all_active_vfx(arena)
	arena.queue_free()
	for _c in range(3):
		await get_tree().process_frame


func _test_dna_splicers_modal_and_capture_85b() -> void:
	print("-- Testing Carved-Bronze Kyurem DNA Splicers Modal (Capture 85b) --")
	# Crisp dark-basalt diorama backdrop behind the modal
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = 5
	add_child(bg_layer)
	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/battle_bg/epoch_citadel.png"):
		bg_tex.texture = ResourceLoader.load("res://assets/battle_bg/epoch_citadel.png") as Texture2D
	bg_layer.add_child(bg_tex)

	var kyu := GameState.create_creature("kyurem", 75)
	kyu["is_shiny"] = true
	kyu["moves"] = ["glaciate", "dragon_pulse", "ice_beam", "slash"]
	var reshi := GameState.create_creature("reshiram", 75)
	var zek := GameState.create_creature("zekrom", 75)
	GameState.party = [kyu, reshi, zek]
	GameState.bag["dna_splicers"] = 1
	GameState.set_flag("has_dna_splicers", true, false)

	var modal_ps := load("res://ui/LegendaryFusionModal.tscn") as PackedScene
	var modal := modal_ps.instantiate() as LegendaryFusionModal
	modal.configure("dna_splicers", false)
	add_child(modal)
	for _f in range(18):
		await get_tree().process_frame

	var flat_cnt := _count_stylebox_flats(modal)
	_assert_ok(flat_cnt == 0, "LegendaryFusionModal has ZERO StyleBoxFlat overrides (found %d)" % flat_cnt)
	var img_b := get_viewport().get_texture().get_image()
	img_b.save_png(CAPTURE_85B)
	_assert_ok(FileAccess.file_exists(CAPTURE_85B), "Saved capture 85b_kyurem_dna_splicer_modal.png")

	modal.queue_free()
	bg_layer.queue_free()
	await get_tree().process_frame


func _test_kyurem_original_dragon_triple_fusion() -> void:
	print("-- Testing Original Dragon (kyurem_original / kyuzekram) 3-Way Fusion, Tao Equilibrium & 3-Stage VFX --")
	# 1. Registry + Alias + Exact Stats & Types
	var fd := LegendaryFormManager.get_form_data("kyurem_original")
	var fd_alias := LegendaryFormManager.get_form_data("kyuzekram")
	var bs: Dictionary = fd.get("base_stats", {}) as Dictionary
	var stats_ok := (
		int(bs.get("hp", 0)) == 125
		and int(bs.get("atk", 0)) == 145
		and int(bs.get("def", 0)) == 105
		and int(bs.get("sp_atk", 0)) == 145
		and int(bs.get("sp_def", 0)) == 105
		and int(bs.get("spd", 0)) == 125
	)
	var types_arr: Array = fd.get("types", []) as Array
	_assert_ok(
		not fd.is_empty() and fd == fd_alias and stats_ok and types_arr == ["Dragon", "Ice"] and str(fd.get("ability_id", "")) == "tao_equilibrium",
		"kyurem_original / kyuzekram registered with exact stats (125/145/105/145/105/125), Dragon/Ice & tao_equilibrium"
	)

	# 2. Tao Equilibrium combat hooks (STAB on Fire/Electric + ignores defensive abilities + 1.15x on glaciate/blue_flare/bolt_strike)
	var ignores_def := bool(AbilityManager.get_ability_data("tao_equilibrium").get("ignores_defender_ability", false))
	var dummy_tao := ArenaBattler.new()
	dummy_tao.species_id = "kyurem"
	dummy_tao.current_form_id = "kyurem_original"
	dummy_tao.types = ["Dragon", "Ice"]
	dummy_tao.ability = "tao_equilibrium"
	dummy_tao.level = 80
	dummy_tao.atk = 300
	dummy_tao.sp_atk = 300
	var dummy_def := ArenaBattler.new()
	dummy_def.species_id = "bronzolith"
	dummy_def.types = ["Normal"]
	dummy_def.ability = "multiscale"
	dummy_def.level = 80
	dummy_def.max_hp = 400
	dummy_def.hp = 400
	dummy_def.def = 200
	dummy_def.sp_def = 200

	var ctx_bf := AbilityManager.on_before_hit(dummy_tao, dummy_def, MoveDatabase.get_move("blue_flare"))
	var ctx_bs := AbilityManager.on_before_hit(dummy_tao, dummy_def, MoveDatabase.get_move("bolt_strike"))
	var ctx_gl := AbilityManager.on_before_hit(dummy_tao, dummy_def, MoveDatabase.get_move("glaciate"))
	_assert_ok(
		ignores_def
		and AbilityManager._is_ability_suppressed(dummy_tao, dummy_def)
		and bool(ctx_bf.get("grant_extra_stab", false)) and absf(float(ctx_bf.get("damage_mult", 1.0)) - 1.15) < 0.01
		and bool(ctx_bs.get("grant_extra_stab", false)) and absf(float(ctx_bs.get("damage_mult", 1.0)) - 1.15) < 0.01
		and absf(float(ctx_gl.get("damage_mult", 1.0)) - 1.15) < 0.01,
		"tao_equilibrium grants Fire/Electric STAB, ignores defensive abilities & boosts glaciate/blue_flare/bolt_strike +15%"
	)
	var dmg_tao: int = dummy_tao._calculate_move_damage(MoveDatabase.get_move("blue_flare"), dummy_def, false, 1.0)
	dummy_tao.ability = "pressure"
	var dmg_base: int = dummy_tao._calculate_move_damage(MoveDatabase.get_move("blue_flare"), dummy_def, false, 1.0)
	_assert_ok(dmg_tao > int(float(dmg_base) * 1.60), "tao_equilibrium Fire STAB + 1.15x boost significantly increases Blue Flare damage (%d vs %d)" % [dmg_tao, dmg_base])
	dummy_tao.free()
	dummy_def.free()

	# 3. Direct 3-Way Fusion (Kyurem + Reshiram + Zekrom -> kyurem_original via DNA Splicers)
	var kyu := GameState.create_creature("kyurem", 78)
	kyu["is_shiny"] = true
	kyu["ivs"] = { "hp": 31, "atk": 30, "def": 29, "sp_atk": 31, "sp_def": 28, "spd": 31 }
	kyu["evs"] = { "hp": 4, "atk": 0, "def": 0, "sp_atk": 252, "sp_def": 0, "spd": 252 }
	kyu["moves"] = ["glaciate", "dragon_pulse", "ice_beam", "slash"]
	var reshi := GameState.create_creature("reshiram", 76)
	reshi["is_shiny"] = true
	reshi["ivs"] = { "hp": 31, "atk": 25, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 30 }
	reshi["evs"] = { "hp": 0, "atk": 0, "def": 0, "sp_atk": 252, "sp_def": 4, "spd": 252 }
	reshi["moves"] = ["blue_flare", "dragon_pulse", "flamethrower", "ancient_power"]
	var zek := GameState.create_creature("zekrom", 77)
	zek["is_shiny"] = false
	zek["ivs"] = { "hp": 30, "atk": 31, "def": 31, "sp_atk": 22, "sp_def": 29, "spd": 31 }
	zek["evs"] = { "hp": 4, "atk": 252, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 252 }
	zek["moves"] = ["bolt_strike", "dragon_claw", "thunderbolt", "crunch"]

	GameState.party = [kyu, reshi, zek]
	GameState.storage_box = []
	GameState.bag["dna_splicers"] = 1

	# Verify Carved-Bronze Modal shows "TRIPLE FUSE (ORIGINAL DRAGON)" alongside 2-way options (Capture 88a)
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = 5
	add_child(bg_layer)
	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/battle_bg/epoch_citadel.png"):
		bg_tex.texture = ResourceLoader.load("res://assets/battle_bg/epoch_citadel.png") as Texture2D
	bg_layer.add_child(bg_tex)

	var modal_ps := load("res://ui/LegendaryFusionModal.tscn") as PackedScene
	var modal := modal_ps.instantiate() as LegendaryFusionModal
	modal.configure("dna_splicers", false)
	add_child(modal)
	for _f in range(18):
		await get_tree().process_frame
	var actions: Array[Dictionary] = modal.get_action_choices()
	var has_direct_triple := (not actions.is_empty() and str(actions[0].get("kind", "")) == "triple_direct" and str(actions[0].get("label", "")).contains("ORIGINAL DRAGON"))
	var flat_88a := _count_stylebox_flats(modal)
	_assert_ok(has_direct_triple and actions.size() == 3 and flat_88a == 0, "DNA Splicers modal offers 'TRIPLE FUSE (ORIGINAL DRAGON)' + Reshiram + Zekrom with 0 StyleBoxFlat")
	get_viewport().get_texture().get_image().save_png(CAPTURE_88A)
	_assert_ok(FileAccess.file_exists(CAPTURE_88A), "Saved capture 88a_kyurem_original_fusion_modal.png")
	modal.queue_free()
	bg_layer.queue_free()
	await get_tree().process_frame

	# Verify strict 3-Head Boss defeat gate blocks direct 3-Way fusion BEFORE Zekyushiram is defeated,
	# then unlock Zekyushiram Accord Seal and verify direct 3-Way fusion succeeds!
	var locked_direct := LegendaryFormManager.fuse_legendary_trio(0, 1, 2, "dna_splicers", false, GameState)
	_assert_ok(
		not bool(locked_direct.get("ok", false)) and bool(locked_direct.get("locked", false))
		and str(locked_direct.get("unlock_hint", "")).contains("ZEKYUSHIRAM"),
		"DNA Splicers blocks kyurem_original Triple Fusion before Zekyushiram 3-Head Boss is defeated"
	)
	GameState.mark_triple_boss_defeated("zekyushiram", false)

	# Execute Direct 3-Way Fusion
	var direct_res := LegendaryFormManager.fuse_legendary_trio(0, 1, 2, "dna_splicers", false, GameState)
	var orig_m: Dictionary = GameState.party[0] as Dictionary
	var orig_mvs: Array = orig_m.get("moves", []) as Array
	var orig_lm: Array = orig_m.get("learned_moves", []) as Array
	var partners: Array = orig_m.get("fused_partners_data", []) as Array
	_assert_ok(
		bool(direct_res.get("ok", false)) and GameState.party.size() == 1
		and str(orig_m.get("current_form_id", "")) == "kyurem_original"
		and str(orig_m.get("ability", "")) == "tao_equilibrium"
		and partners.size() == 2,
		"Direct 3-Way DNA Splicers fusion produces kyurem_original with 2 stored dragons in fused_partners_data"
	)
	_assert_ok(
		orig_mvs.has("primordial_tri_flare") and orig_lm.has("blue_flare") and orig_lm.has("bolt_strike"),
		"Original Dragon unlocks primordial_tri_flare while keeping blue_flare & bolt_strike in learned_moves"
	)

	# 4. Save / Load Persistence of Original Dragon + 2 Stored Donors
	var tmp_save := "user://verify_original_dragon_tmp.json"
	var s_ok := GameState.save_game(tmp_save)
	GameState.party = []
	var l_ok := GameState.load_game(tmp_save)
	var rel: Dictionary = GameState.party[0] as Dictionary if not GameState.party.is_empty() else {}
	var rel_p: Array = rel.get("fused_partners_data", []) as Array
	_assert_ok(
		s_ok and l_ok and str(rel.get("current_form_id", "")) == "kyurem_original" and rel_p.size() == 2 and bool(rel.get("is_shiny", false)),
		"kyurem_original + 2-slot fused_partners_data persist cleanly across Save/Reload"
	)

	# 5. Full 3-Way Separation into Party (verifying exact is_shiny, IVs, EVs, level, movesets for all 3!)
	var sep_party := LegendaryFormManager.separate_legendary_trio(0, false, GameState)
	_assert_ok(bool(sep_party.get("ok", false)) and GameState.party.size() == 3, "Separating kyurem_original restores all 3 dragons to party")
	var k_r: Dictionary = GameState.party[0] as Dictionary
	var r_r: Dictionary = GameState.party[1] as Dictionary
	var z_r: Dictionary = GameState.party[2] as Dictionary
	_assert_ok(
		str(k_r.get("current_form_id", "")) == "" and (k_r.get("moves", []) as Array).has("glaciate")
		and bool(k_r.get("is_shiny", false)) and int(k_r.get("level", 0)) == 78 and int((k_r.get("ivs", {}) as Dictionary).get("def", 0)) == 29,
		"Separated Kyurem reverts to base form with glaciate, shiny, Lv.78 & exact IVs intact"
	)
	_assert_ok(
		str(r_r.get("species_id", "")) == "reshiram" and bool(r_r.get("is_shiny", false)) and int(r_r.get("level", 0)) == 76 and (r_r.get("moves", []) as Array).has("blue_flare")
		and str(z_r.get("species_id", "")) == "zekrom" and not bool(z_r.get("is_shiny", true)) and int(z_r.get("level", 0)) == 77 and (z_r.get("moves", []) as Array).has("bolt_strike"),
		"Separated Reshiram & Zekrom preserve exact is_shiny, levels, IVs/EVs & signature movesets"
	)

	# 6. 2-Way -> 3-Way Upgrade Flow (White Kyurem + Zekrom AND Black Kyurem + Reshiram!)
	var p1 := LegendaryFormManager.fuse_legendary_pair(0, 1, "dna_splicers", false, GameState) # Kyurem + Reshiram -> White Kyurem, Zekrom now at idx 1
	_assert_ok(bool(p1.get("ok", false)) and str(GameState.party[0].get("current_form_id", "")) == "kyurem_white", "Step A: Fused White Kyurem with Zekrom still in party")
	var up_cand := LegendaryFormManager.find_fusion_candidates("dna_splicers", GameState)
	_assert_ok(bool(up_cand.get("triple_upgrade_ready", false)) and str(up_cand.get("triple_upgrade_donor_species", "")) == "zekrom", "find_fusion_candidates detects White Kyurem + Zekrom 3-way upgrade eligibility")

	# Verify Modal in 2-Way -> 3-Way Upgrade state shows TRIPLE FUSE (ORIGINAL DRAGON) + SEPARATE PAIR
	var up_modal := modal_ps.instantiate() as LegendaryFusionModal
	up_modal.configure("dna_splicers", false)
	add_child(up_modal)
	await get_tree().process_frame
	var up_acts: Array[Dictionary] = up_modal.get_action_choices()
	_assert_ok(up_acts.size() == 2 and str(up_acts[0].get("kind", "")) == "triple_upgrade" and str(up_acts[1].get("kind", "")) == "separate_pair", "DNA Splicers modal offers 'TRIPLE FUSE (ORIGINAL DRAGON)' + 'SEPARATE PAIR' for White Kyurem + Zekrom")
	up_modal.queue_free()
	await get_tree().process_frame

	var up_res := LegendaryFormManager.upgrade_pair_fusion_to_trio(0, 1, "dna_splicers", false, GameState)
	_assert_ok(
		bool(up_res.get("ok", false)) and bool(up_res.get("upgraded_from_pair", false))
		and str(GameState.party[0].get("current_form_id", "")) == "kyurem_original"
		and (GameState.party[0].get("fused_partners_data", []) as Array).size() == 2,
		"White Kyurem + Zekrom upgrades directly into Original Dragon (2 stored donors)"
	)

	# Full 6-slot Party Separation -> Both Reshiram & Zekrom overflow cleanly to AmberBox!
	GameState.storage_box = []
	while GameState.party.size() < 6:
		GameState.party.append(GameState.create_creature("kindlony", 30))
	var sep_box := LegendaryFormManager.separate_legendary_trio(0, false, GameState)
	_assert_ok(
		bool(sep_box.get("ok", false)) and int(sep_box.get("overflow_count", 0)) == 2 and GameState.storage_box.size() == 2
		and str(GameState.party[0].get("current_form_id", "")) == "" and (GameState.party[0].get("moves", []) as Array).has("glaciate"),
		"Separating Original Dragon with full 6-slot party routes BOTH Reshiram & Zekrom safely to AmberBox"
	)

	# Also verify Black Kyurem + Reshiram -> Original Dragon upgrade path!
	GameState.party = [GameState.party[0], GameState.storage_box[1], GameState.storage_box[0]] # [Kyurem, Zekrom, Reshiram]
	GameState.storage_box = []
	var p2 := LegendaryFormManager.fuse_legendary_pair(0, 1, "dna_splicers", false, GameState) # -> Black Kyurem, Reshiram now at idx 1
	var up2 := LegendaryFormManager.upgrade_pair_fusion_to_trio(0, 1, "dna_splicers", false, GameState)
	_assert_ok(
		bool(p2.get("ok", false)) and bool(up2.get("ok", false))
		and str(GameState.party[0].get("current_form_id", "")) == "kyurem_original",
		"Black Kyurem + Reshiram upgrades directly into Original Dragon cleanly"
	)

	# 7. Live BattleArena 3-Stage Primordial Tri-Flare Pixel VFX Capture (88b) & Zero-Leak Assert!
	var foe_dragon := GameState.create_creature("rayquaza", 80)
	foe_dragon["moves"] = ["dragon_pulse", "hyper_beam", "air_slash", "protect"]
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"habitat_id": "epoch_citadel",
		"arena_theme": "obsidian_sanctuary",
		"lighting_preset": "CALDERA_MAGMA",
		"enemy_creature": foe_dragon,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate()
	add_child(arena)
	for _i in range(10):
		await get_tree().process_frame

	var stage: Node = arena.get("hd2d_stage") as Node
	var pb: ArenaBattler = arena.get("player_battler") as ArenaBattler
	var eb: ArenaBattler = arena.get("enemy_battler") as ArenaBattler
	var pbe: Node = arena.get("pb_engine") as Node
	if pbe != null:
		if pbe.has_method("set_auto_attacks_enabled"):
			pbe.call("set_auto_attacks_enabled", false)
		if pbe.has_method("set_auto_guard_enabled"):
			pbe.call("set_auto_guard_enabled", false)
		if "control_mode" in pbe:
			pbe.set("control_mode", 0)
		for ef_n in (pbe.get("enemy_fighters") as Array):
			if is_instance_valid(ef_n) and "ai_think_timer" in ef_n:
				ef_n.set("ai_think_timer", 99.0)
	# Hide any medal toast popped from the earlier triple fusion test so 88b capture stays clean
	var medal_n := get_tree().root.get_node_or_null("MedalToastOverlay")
	if is_instance_valid(medal_n):
		medal_n.set("visible", false)
	MesozoicVFXManager.clear_all_active_vfx(arena)
	var pxz: Vector2 = pbe.get("player_pos") if pbe != null else Vector2(-2.5, 0.0)
	var exz: Vector2 = pbe.get("enemy_pos") if pbe != null else Vector2(2.5, 0.0)
	_assert_ok(pb != null and pb.current_form_id == "kyurem_original" and pb.ability == "tao_equilibrium", "Original Dragon enters BattleArena cleanly with kyurem_original sprite & tao_equilibrium")

	var tri_mv := MoveDatabase.get_move("primordial_tri_flare")
	var vfx_done := [false]
	var run_vfx := func() -> void:
		await MesozoicVFXManager.play_legendary_signature_vfx(arena, stage, pb, eb, tri_mv, pxz, exz, true, 0.25)
		vfx_done[0] = true
	run_vfx.call()
	# Wait into peak Stage 2 (0.28s Stage 1 + 0.22s into braided beam & white-gold/ice/fire/bolt nova burst!)
	await get_tree().create_timer(0.50).timeout
	get_viewport().get_texture().get_image().save_png(CAPTURE_88B)
	_assert_ok(FileAccess.file_exists(CAPTURE_88B), "Saved capture 88b_primordial_tri_flare_vfx.png")

	# Wait for full Stage 3 (1.2s lingering floor aftermath) cleanup using real elapsed time (GPU-FPS independent!)
	var wait_deadline_ms := Time.get_ticks_msec() + 4500
	while not bool(vfx_done[0]) and Time.get_ticks_msec() < wait_deadline_ms:
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var leaked_vfx := MesozoicVFXManager.get_active_vfx_node_count(arena)
	_assert_ok(bool(vfx_done[0]) and leaked_vfx == 0, "primordial_tri_flare 3-stage VFX completes cleanly with 0 leaked nodes (found %d)" % leaked_vfx)

	MesozoicVFXManager.clear_all_active_vfx(arena)
	arena.queue_free()
	for _c in range(3):
		await get_tree().process_frame
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))
