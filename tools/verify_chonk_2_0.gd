extends Node

## Automated Verification Suite for Chonk 2.0 (`chonk_2_0`)
## (res://tools/verify_chonk_2_0.gd / .tscn)

var _passed: int = 0
var _failed: int = 0
var _captured_battle_payload: Dictionary = {}


func start_battle(payload: Dictionary) -> void:
	_captured_battle_payload = payload.duplicate(true)


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: CHONK 2.0 VERIFICATION ===")

	# 1. JSON & ChonkSpeciesDB integrity
	var raw_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ChonkSpeciesDB.DATA_PATH))
	var raw: Dictionary = raw_parsed as Dictionary if raw_parsed is Dictionary else {}
	_assert_ok(
		not raw.is_empty() and str(raw.get("species_id", "")) == "chonk_2_0",
		"data/chonk_2_0.json loads cleanly with species_id='chonk_2_0'"
	)
	_assert_ok(
		GameState.has_species("chonk_2_0") and ChonkSpeciesDB.is_chonk("chonk_2_0"),
		"GameState & ChonkSpeciesDB recognize chonk_2_0"
	)

	# 2. Creature instantiation: types, exact base stats (515 BST), weight 999.9 kg, abilities, core moves
	GameState.reset_for_new_game(false)
	var chonk: Dictionary = GameState.create_creature("chonk_2_0", 50)
	var bs: Dictionary = chonk.get("base_stats", {}) as Dictionary
	var sp_data: Dictionary = GameState.get_species_data("chonk_2_0")
	var types_arr: Array = chonk.get("types", []) as Array
	var std_abs: Array[String] = GameState.get_species_standard_abilities("chonk_2_0")
	var ha_id: String = GameState.get_species_hidden_ability("chonk_2_0")
	var bst: int = int(bs.get("hp", 0)) + int(bs.get("atk", 0)) + int(bs.get("def", 0)) + int(bs.get("sp_atk", 0)) + int(bs.get("sp_def", 0)) + int(bs.get("spd", 0))

	_assert_ok(
		str(chonk.get("display_name", "")) == "Chonk 2.0"
		and types_arr.size() == 2 and types_arr.has("Normal") and types_arr.has("Rock"),
		"Chonk 2.0 has display_name='Chonk 2.0' and Normal/Rock typing",
		"name=%s types=%s" % [str(chonk.get("display_name", "")), str(types_arr)]
	)
	_assert_ok(
		int(bs.get("hp", 0)) == 165
		and int(bs.get("atk", 0)) == 110
		and int(bs.get("def", 0)) == 130
		and int(bs.get("sp_atk", 0)) == 30
		and int(bs.get("sp_def", 0)) == 70
		and int(bs.get("spd", 0)) == 10
		and bst == 515,
		"Chonk 2.0 base stats match exact 165/110/130/30/70/10 (515 BST)",
		"stats=%s bst=%d" % [str(bs), bst]
	)
	_assert_ok(
		absf(float(sp_data.get("weight_kg", 0.0)) - 999.9) < 0.01,
		"Chonk 2.0 weight_kg == 999.9 kg",
		"weight=%.1f" % float(sp_data.get("weight_kg", 0.0))
	)
	_assert_ok(
		std_abs == ["thick_fat"] and ha_id == "unaware" and str(chonk.get("ability", "")) == "thick_fat",
		"Chonk 2.0 abilities: thick_fat (standard) & unaware (hidden)",
		"std=%s ha=%s inst=%s" % [str(std_abs), ha_id, str(chonk.get("ability", ""))]
	)

	# 3. Core moveset & MoveDatabase registration (exact active 4-move loadout!)
	var active_moves: Array = chonk.get("moves", []) as Array
	var core_moves: Array[String] = ["tectonic_belly_flop", "heavy_slam", "slack_off", "earthquake"]
	var core_all_present := active_moves.size() == 4
	for mid in core_moves:
		if not active_moves.has(mid) or MoveDatabase.get_move(mid) == null:
			core_all_present = false
	var learnset_ok := true
	for row_v in GameState.get_species_learnset("chonk_2_0"):
		var row: Dictionary = row_v as Dictionary
		if MoveDatabase.get_move(str(row.get("move_id", ""))) == null:
			learnset_ok = false
	_assert_ok(
		core_all_present and learnset_ok,
		"Active 4-move loadout matches exact [tectonic_belly_flop, heavy_slam, slack_off, earthquake] in MoveDatabase",
		"active=%s" % str(active_moves)
	)

	# 4. Signature move Tectonic Belly Flop exact spec
	var tbf: MoveVFXData = MoveDatabase.get_move("tectonic_belly_flop")
	var expected_desc := "Drops all 999.9 kg onto the target. Ignores evasion and shakes the arena."
	_assert_ok(
		tbf != null
		and tbf.display_name == "Tectonic Belly Flop"
		and tbf.element_type == "Normal"
		and tbf.category == MoveVFXData.Category.PHYSICAL
		and tbf.power == 110
		and absf(tbf.accuracy - 0.95) < 0.001
		and tbf.ignores_evasion
		and tbf.cant_be_dodged
		and tbf.description == expected_desc,
		"tectonic_belly_flop matches exact Normal/Physical 110 Power / 95% Acc / ignores_evasion spec"
	)

	var hslam: MoveVFXData = MoveDatabase.get_move("heavy_slam")
	var sloff: MoveVFXData = MoveDatabase.get_move("slack_off")
	_assert_ok(
		hslam != null and hslam.element_type == "Steel" and hslam.power == 120
		and sloff != null and sloff.category == MoveVFXData.Category.STATUS and absf(sloff.heal_percent - 0.50) < 0.001,
		"heavy_slam (120 Steel) & slack_off (50% heal) registered accurately"
	)

	# 5. Thick Fat (0.5x Fire & Ice) & Unaware (ignore attacker stat boosts) in AbilityManager
	var atk_b := ArenaBattler.new()
	var def_b := ArenaBattler.new()
	add_child(atk_b)
	add_child(def_b)
	atk_b.load_species("kindlony", false, 50)
	def_b.load_species("chonk_2_0", false, 50)
	def_b.ability = "thick_fat"

	var fire_mv: MoveVFXData = MoveDatabase.get_move("flamethrower")
	var ice_mv: MoveVFXData = MoveDatabase.get_move("ice_beam")
	var norm_mv: MoveVFXData = MoveDatabase.get_move("tackle")
	var res_fire: Dictionary = AbilityManager.on_before_hit(atk_b, def_b, fire_mv, { "preview_only": true })
	var res_ice: Dictionary = AbilityManager.on_before_hit(atk_b, def_b, ice_mv, { "preview_only": true })
	var res_norm: Dictionary = AbilityManager.on_before_hit(atk_b, def_b, norm_mv, { "preview_only": true })
	_assert_ok(
		absf(float(res_fire.get("damage_mult", 1.0)) - 0.5) < 0.001
		and absf(float(res_ice.get("damage_mult", 1.0)) - 0.5) < 0.001
		and absf(float(res_norm.get("damage_mult", 1.0)) - 1.0) < 0.001,
		"Thick Fat halves incoming Fire (0.5x) & Ice (0.5x) while leaving Normal (1.0x) untouched",
		"fire=%.2f ice=%.2f norm=%.2f" % [float(res_fire.get("damage_mult", 1.0)), float(res_ice.get("damage_mult", 1.0)), float(res_norm.get("damage_mult", 1.0))]
	)

	def_b.ability = "unaware"
	var res_unaware: Dictionary = AbilityManager.on_before_hit(atk_b, def_b, norm_mv, { "preview_only": true })
	_assert_ok(
		bool(res_unaware.get("ignore_attacker_stages", false)),
		"Hidden Ability Unaware sets ignore_attacker_stages=true"
	)

	# 6. ignores_evasion bypasses Ash Veil evasion penalty in Volcanic Ashfall
	var prev_ow_weather := GameState.active_battle_overworld_weather
	GameState.active_battle_overworld_weather = "volcanic_ashfall"
	def_b.ability = "ash_veil"
	var perfect_bypass := MoveVFXData.new()
	perfect_bypass.move_id = "tectonic_belly_flop_test"
	perfect_bypass.element_type = "Normal"
	perfect_bypass.category = MoveVFXData.Category.PHYSICAL
	perfect_bypass.accuracy = 1.0
	perfect_bypass.ignores_evasion = true
	var bypass_hits := 0
	for _i in range(40):
		if atk_b._roll_move_accuracy(perfect_bypass, false, def_b):
			bypass_hits += 1
	GameState.active_battle_overworld_weather = prev_ow_weather
	_assert_ok(
		bypass_hits == 40,
		"ignores_evasion bypasses Ash Veil accuracy/evasion penalty cleanly",
		"hits=%d/40" % bypass_hits
	)
	atk_b.queue_free()
	def_b.queue_free()

	# 7. Heavy Ball 4.0x catch multiplier from 999.9 kg weight
	var heavy_mult: float = PokeBallDatabase.compute_ball_multiplier(
		"heavy_ball", "chonk_2_0", 50, ArenaBattler.StatusCondition.NONE, {}, false
	)
	var expected_heavy: float = BalanceConfig.get_active().heavy_ball_tier3_mult
	_assert_ok(
		absf(heavy_mult - expected_heavy) < 0.001 and heavy_mult >= 4.0,
		"Heavy Ball grants max tier3 multiplier (%.1fx) for 999.9 kg Chonk 2.0" % heavy_mult,
		"got=%.2f expected=%.2f" % [heavy_mult, expected_heavy]
	)

	# 8. 96x96 Sprite, Curated Shiny Palette, Signature VFX Registry, and Basin Paleodex entry
	var tex: Texture2D = BW2SpriteAtlas.get_species_texture("chonk_2_0")
	_assert_ok(
		tex != null and tex.get_width() == 96 and tex.get_height() == 96,
		"BW2SpriteAtlas resolves crisp 96x96 Gen 5 sprite for chonk_2_0"
	)

	var shiny_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/shiny_palettes.json"))
	var shiny_pals: Dictionary = (shiny_parsed as Dictionary).get("palettes", {}) as Dictionary if shiny_parsed is Dictionary else {}
	var chonk_shiny: Dictionary = shiny_pals.get("chonk_2_0", {}) as Dictionary
	_assert_ok(
		str(chonk_shiny.get("shadow", "")).to_upper() == "#3A2D32"
		and str(chonk_shiny.get("midtone", "")).to_upper() == "#E8B84B"
		and str(chonk_shiny.get("highlight", "")).to_upper() == "#FFF5D6",
		"Curated 3-zone Shiny Palette matches [#3A2D32, #E8B84B, #FFF5D6]"
	)

	var has_sig_vfx: bool = MesozoicVFXManager.has_signature_vfx_for_move("tectonic_belly_flop")
	var sig_entry: Dictionary = MesozoicVFXManager.get_signature_vfx_entry("tectonic_belly_flop")
	var sig_stages: Dictionary = sig_entry.get("stages", {}) as Dictionary
	var sig_impact: Dictionary = sig_stages.get("impact", {}) as Dictionary
	_assert_ok(
		has_sig_vfx and int(sig_impact.get("shake_px", 0)) == 8,
		"Signature VFX registry registers tectonic_belly_flop with 8px seismic impact shake",
		"has=%s shake_px=%d" % [str(has_sig_vfx), int(sig_impact.get("shake_px", 0))]
	)

	var expected_lore := "Scientists attempted to engineer a sleeker, faster prehistoric guardian. The prototype immediately ate the lab's entire supply of Amber Berries and achieved maximum orb."
	var found_dex_entry: Dictionary = {}
	for entry_v in GameState.get_basin_paleodex_catalog():
		var e: Dictionary = entry_v as Dictionary
		if str(e.get("id", "")) == "chonk_2_0":
			found_dex_entry = e
			break
	_assert_ok(
		not found_dex_entry.is_empty() and str(found_dex_entry.get("blurb", "")) == expected_lore,
		"Basin Paleodex contains chonk_2_0 with exact 'maximum orb' entry"
	)

	# 9. BattleArena live boot with flat ChonkEncounter static payload (Lv. 25, thick_fat, flag_on_capture)
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("chonk_2_0", 50))
	GameState.pending_battle_context = {
		"mode": "wild",
		"species_id": "chonk_2_0",
		"level": 25,
		"ability": "thick_fat",
		"is_static": true,
		"is_shiny": false,
		"flag_on_capture": "chonk_2_0_caught",
		"source": "gag_chonk_2_0",
		"habitat_id": "triassic_basin",
		"arena_theme": "triassic_basin",
	}
	var battle_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := battle_ps.instantiate()
	add_child(arena)
	await get_tree().process_frame
	await get_tree().process_frame
	var pb: ArenaBattler = arena.get("player_battler") as ArenaBattler
	var eb: ArenaBattler = arena.get("enemy_battler") as ArenaBattler
	_assert_ok(
		pb != null and eb != null and pb.species_id == "chonk_2_0" and eb.species_id == "chonk_2_0" and eb.level == 25 and eb.ability == "thick_fat",
		"BattleArena boots live Lv. 25 Chonk 2.0 from flat ChonkEncounter payload with Thick Fat cleanly",
		"pb=%s eb=%s lv=%d ab=%s" % [pb.species_id if pb != null else "null", eb.species_id if eb != null else "null", eb.level if eb != null else -1, eb.ability if eb != null else "null"]
	)
	arena.queue_free()
	await get_tree().process_frame

	# 10. ChonkEncounter static overworld scene: breathing squish, poke toast/payload, capture flag hide
	GameState.reset_for_new_game(false)
	var ce_ps := load("res://scenes/world/mechanics/ChonkEncounter.tscn") as PackedScene
	_assert_ok(ce_ps != null, "ChonkEncounter.tscn loads cleanly")
	if ce_ps != null:
		var ce := ce_ps.instantiate() as ChonkEncounter
		add_child(ce)
		await get_tree().process_frame
		var pivot := ce.get_node_or_null("ChonkPivot") as Node2D
		ce._process(0.35)
		var squish_ok := pivot != null and absf(pivot.scale.x - 1.0) > 0.01 and absf((pivot.scale.x - 1.0) + (pivot.scale.y - 1.0)) < 0.001
		_assert_ok(
			ce.visible and ce.monitoring and squish_ok,
			"ChonkEncounter initializes visible with symmetric chonky breathing squish",
			"vis=%s scale=%s" % [str(ce.visible), str(pivot.scale) if pivot != null else "null"]
		)
		var emitted_payload: Array[Dictionary] = []
		ce.chonk_encounter_started.connect(func(p: Dictionary) -> void: emitted_payload.append(p))
		_captured_battle_payload.clear()
		await ce.interact(null)
		var ep: Dictionary = emitted_payload[0] if not emitted_payload.is_empty() else {}
		_assert_ok(
			not ep.is_empty()
			and str(ep.get("species_id", "")) == "chonk_2_0"
			and int(ep.get("level", 0)) == 25
			and str(ep.get("ability", "")) == "thick_fat"
			and bool(ep.get("is_static", false))
			and str(ep.get("flag_on_capture", "")) == "chonk_2_0_caught"
			and str(ep.get("source", "")) == "gag_chonk_2_0"
			and str(_captured_battle_payload.get("species_id", "")) == "chonk_2_0",
			"Poking ChonkEncounter emits exact payload and triggers scene.start_battle()",
			"ep=%s" % str(ep)
		)
		GameState.set_flag("chonk_2_0_caught", true)
		await get_tree().process_frame
		_assert_ok(
			not ce.visible and not ce.monitoring,
			"ChonkEncounter hides and disables monitoring immediately once chonk_2_0_caught is set"
		)
		ce.queue_free()
		await get_tree().process_frame

	# 11. Basalt Haven placement + HD2DOverworldStage 3D billboard mirror check
	GameState.reset_for_new_game(false)
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	if bh_ps != null:
		var bh := bh_ps.instantiate()
		add_child(bh)
		await get_tree().process_frame
		await get_tree().process_frame
		var bh_chonk := bh.find_child("ChonkEncounterBasalt", true, false) as ChonkEncounter
		var hd2d_bb := bh.find_child("HD2DChonk_ChonkEncounterBasalt", true, false) as Node3D
		var chonk_sign := bh.find_child("ChonkNoticeSign", true, false) as DynamicLoreNPC
		var hd2d_sign := bh.find_child("HD2DChonkNoticeSign", true, false) as Node3D
		_assert_ok(
			bh_chonk != null and bh_chonk.position == Vector2(396, 408) and hd2d_bb != null and hd2d_bb.visible,
			"Basalt Haven mounts ChonkEncounterBasalt at (396, 408) with live 3D HD-2D billboard",
			"node=%s pos=%s bb=%s" % [str(bh_chonk != null), str(bh_chonk.position) if bh_chonk != null else "null", str(hd2d_bb != null)]
		)
		var expected_sign := "NOTICE: Chonk 1.0 was too aerodynamic. Chonk 2.0 has corrected this issue. Do not feed after midnight."
		var sign_res: Dictionary = chonk_sign.resolve_active_dialogue() if chonk_sign != null else {}
		var sign_lines: PackedStringArray = sign_res.get("lines", PackedStringArray()) as PackedStringArray
		_assert_ok(
			chonk_sign != null
			and chonk_sign.position == Vector2(372, 414)
			and sign_lines.size() == 1
			and sign_lines[0] == expected_sign
			and hd2d_sign != null
			and absf(hd2d_sign.scale.x - 0.76) < 0.01,
			"Tiny wooden sign beside Chonk 2.0 renders in 2D & 3D HD-2D with exact NOTICE text",
			"lines=%s sign3d=%s" % [str(sign_lines), str(hd2d_sign != null)]
		)
		GameState.set_flag("chonk_2_0_caught", true)
		await get_tree().process_frame
		await get_tree().process_frame
		_assert_ok(
			bh_chonk != null and not bh_chonk.visible and hd2d_bb != null and not hd2d_bb.visible,
			"Capturing Chonk 2.0 hides both 2D encounter and 3D HD-2D billboard in Basalt Haven"
		)
		bh.queue_free()
		await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("CHONK 2.0 VERIFICATION SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
