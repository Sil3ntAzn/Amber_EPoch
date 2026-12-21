extends Node

## Automated Verification Suite for Cinnamoroll-inspired Chonk 2.0 (`chonk_2_0`, #480)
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
	print("=== AMBER EPOCH: CHONK 2.0 (#480 CINNAMOROLL) VERIFICATION ===")

	# 1. res://data/pokemon_data.json ("480") & data/chonk_2_0.json & ChonkSpeciesDB integrity
	ChonkSpeciesDB.reload()
	var pd_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ChonkSpeciesDB.POKEMON_DATA_PATH))
	var pd_root: Dictionary = pd_parsed as Dictionary if pd_parsed is Dictionary else {}
	var pd_480: Dictionary = pd_root.get("480", {}) as Dictionary
	var pd_sprites: Dictionary = pd_480.get("sprites", {}) as Dictionary
	_assert_ok(
		not pd_480.is_empty()
		and str(pd_480.get("name", "")) == "Chonk 2.0"
		and str(pd_480.get("species", "")) == "Cinnamon Roll Pokémon"
		and str(pd_480.get("ability", "")) == "Gluttony / Thick Fat"
		and str(pd_480.get("signature_item", "")) == "Sweet Strawberry"
		and str(pd_sprites.get("front_default", "")) == "res://assets/pokemon/chonk/chonk_2_0_front.png"
		and str(pd_sprites.get("front_shiny", "")) == "res://assets/pokemon/chonk/chonk_2_0_shiny.png"
		and str(pd_sprites.get("overworld", "")) == "res://assets/pokemon/chonk/chonk_2_0_overworld.png",
		"data/pokemon_data.json registers exact #480 Chonk 2.0 Cinnamon Roll Pokémon entry & sprites"
	)

	var raw_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ChonkSpeciesDB.DATA_PATH))
	var raw: Dictionary = raw_parsed as Dictionary if raw_parsed is Dictionary else {}
	_assert_ok(
		not raw.is_empty() and str(raw.get("species_id", "")) == "chonk_2_0" and int(raw.get("dex_id", 0)) == 480,
		"data/chonk_2_0.json loads cleanly with species_id='chonk_2_0' and dex_id=480"
	)
	_assert_ok(
		GameState.has_species("chonk_2_0") and ChonkSpeciesDB.is_chonk("chonk_2_0"),
		"GameState & ChonkSpeciesDB recognize chonk_2_0"
	)

	# 2. Creature instantiation: Normal/Fairy, exact 160/110/95/45/105/35 (550 BST), Gluttony / Thick Fat, Unaware HA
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
		and types_arr.size() == 2 and types_arr.has("Normal") and types_arr.has("Fairy"),
		"Chonk 2.0 has display_name='Chonk 2.0' and Normal/Fairy typing",
		"name=%s types=%s" % [str(chonk.get("display_name", "")), str(types_arr)]
	)
	_assert_ok(
		int(bs.get("hp", 0)) == 160
		and int(bs.get("atk", 0)) == 110
		and int(bs.get("def", 0)) == 95
		and int(bs.get("sp_atk", 0)) == 45
		and int(bs.get("sp_def", 0)) == 105
		and int(bs.get("spd", 0)) == 35
		and bst == 550,
		"Chonk 2.0 base stats match exact 160/110/95/45/105/35 (550 BST)",
		"stats=%s bst=%d" % [str(bs), bst]
	)
	_assert_ok(
		absf(float(sp_data.get("weight_kg", 0.0)) - 999.9) < 0.01,
		"Chonk 2.0 weight_kg == 999.9 kg",
		"weight=%.1f" % float(sp_data.get("weight_kg", 0.0))
	)
	_assert_ok(
		std_abs.has("gluttony") and std_abs.has("thick_fat") and ha_id == "unaware" and str(chonk.get("ability", "")) == "gluttony",
		"Chonk 2.0 abilities: [gluttony, thick_fat] (standard) & unaware (hidden)",
		"std=%s ha=%s inst=%s" % [str(std_abs), ha_id, str(chonk.get("ability", ""))]
	)

	# 3. Core moveset & MoveDatabase registration
	var active_moves: Array = chonk.get("moves", []) as Array
	var core_moves: Array[String] = ["tectonic_belly_flop", "play_rough", "heavy_slam", "slack_off"]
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
		"Active 4-move loadout matches [tectonic_belly_flop, play_rough, heavy_slam, slack_off] in MoveDatabase",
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

	# 5. Gluttony + Sweet Strawberry early-berry proc, Thick Fat (0.5x Fire & Ice), Unaware
	var atk_b := ArenaBattler.new()
	var def_b := ArenaBattler.new()
	add_child(atk_b)
	add_child(def_b)
	atk_b.load_species("kindlony", false, 50)
	def_b.load_species("chonk_2_0", false, 50)

	# 5a. Gluttony elevates Sweet Strawberry trigger from 33% HP -> 50% HP
	def_b.ability = "gluttony"
	def_b.held_item = "sweet_strawberry"
	def_b.max_hp = 200
	def_b.hp = 96 # 48% HP (<= 50% Gluttony threshold, > 33% normal threshold)
	var norm_mv: MoveVFXData = MoveDatabase.get_move("tackle")
	RelicManager.on_after_hit(atk_b, def_b, norm_mv, 12, {})
	_assert_ok(
		def_b.hp > 140 and def_b.held_item.is_empty(),
		"Gluttony triggers Sweet Strawberry early at <=50% HP (+33% heal) and consumes berry",
		"hp=%d/%d held='%s'" % [def_b.hp, def_b.max_hp, def_b.held_item]
	)

	# 5a-2. Sweet Strawberry in res://data/items.json + 90 HP bag restoration + Chonk 2.0 Fairy & Normal +20% buff
	var items_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	var items_root: Dictionary = items_parsed as Dictionary if items_parsed is Dictionary else {}
	var heal_sec: Dictionary = items_root.get("healing_items", {}) as Dictionary
	var sb_json: Dictionary = heal_sec.get("sweet_strawberry", {}) as Dictionary
	var sb_types: Array = sb_json.get("boost_types", []) as Array
	_assert_ok(
		str(sb_json.get("name", "")) == "Sweet Strawberry"
		and int(sb_json.get("heal_hp", 0)) == 90
		and bool(sb_json.get("held_item", false))
		and str(sb_json.get("species_bonus", "")) == "chonk_2_0"
		and sb_types.has("fairy") and sb_types.has("normal")
		and absf(float(sb_json.get("type_dmg_mult", 1.0)) - 1.20) < 0.001,
		"res://data/items.json registers Sweet Strawberry with 90 HP restoration & Chonk 2.0 Fairy/Normal buff"
	)

	# Bag restoration test
	GameState.party.clear()
	var injured_chonk: Dictionary = GameState.create_creature("chonk_2_0", 35)
	injured_chonk["hp"] = maxi(1, int(injured_chonk.get("max_hp", 140)) - 100)
	var hp_before: int = int(injured_chonk["hp"])
	GameState.party.append(injured_chonk)
	GameState.bag["sweet_strawberry"] = 1
	var use_res: Dictionary = GameState.use_recovery_item(0, "sweet_strawberry", false)
	var hp_after: int = int(GameState.party[0].get("hp", 0))
	_assert_ok(
		bool(use_res.get("ok", false)) and hp_after == hp_before + 90 and int(GameState.bag.get("sweet_strawberry", 0)) == 0,
		"Using Sweet Strawberry from bag restores 90 HP and consumes 1 item",
		"before=%d after=%d" % [hp_before, hp_after]
	)

	# Held-item species-specific Fairy/Normal +20% buff test
	def_b.held_item = "sweet_strawberry"
	atk_b.held_item = "sweet_strawberry"
	var fairy_mv: MoveVFXData = MoveDatabase.get_move("play_rough")
	var steel_mv: MoveVFXData = MoveDatabase.get_move("heavy_slam")
	var chonk_fairy_res: Dictionary = RelicManager.on_before_hit(def_b, atk_b, fairy_mv, {})
	var chonk_norm_res: Dictionary = RelicManager.on_before_hit(def_b, atk_b, tbf, {})
	var chonk_steel_res: Dictionary = RelicManager.on_before_hit(def_b, atk_b, steel_mv, {})
	var other_fairy_res: Dictionary = RelicManager.on_before_hit(atk_b, def_b, fairy_mv, {})
	_assert_ok(
		absf(float(chonk_fairy_res.get("damage_mult", 1.0)) - 1.20) < 0.001
		and absf(float(chonk_norm_res.get("damage_mult", 1.0)) - 1.20) < 0.001
		and absf(float(chonk_steel_res.get("damage_mult", 1.0)) - 1.00) < 0.001
		and absf(float(other_fairy_res.get("damage_mult", 1.0)) - 1.00) < 0.001,
		"Held Sweet Strawberry buffs Chonk 2.0's Fairy (1.20x) & Normal (1.20x) moves while leaving Steel & other species at 1.00x",
		"chonk_fairy=%.2f chonk_norm=%.2f chonk_steel=%.2f other_fairy=%.2f" % [
			float(chonk_fairy_res.get("damage_mult", 1.0)),
			float(chonk_norm_res.get("damage_mult", 1.0)),
			float(chonk_steel_res.get("damage_mult", 1.0)),
			float(other_fairy_res.get("damage_mult", 1.0))
		]
	)
	def_b.held_item = ""
	atk_b.held_item = ""

	# 5a-3. Static Chonk 2.0 50% shiny rate check (+ global Shiny Charm baseline still intact)
	GameState.shiny_charm_awarded = false
	GameState.bag.erase("shiny_charm")
	var base_rolls: int = GameState.get_shiny_charm_total_rolls(0)
	GameState.shiny_charm_awarded = true
	var charm_rolls: int = GameState.get_shiny_charm_total_rolls(0)
	GameState.shiny_charm_awarded = false
	var chonk_shiny_hits := 0
	const CHONK_TRIALS := 400
	for _t in range(CHONK_TRIALS):
		var p_roll: Dictionary = ClassicHomagePayloads.build_chonk_roadblock_payload()
		if bool(p_roll.get("is_shiny", false)):
			chonk_shiny_hits += 1
	var chonk_rate := float(chonk_shiny_hits) / float(CHONK_TRIALS)
	_assert_ok(
		absf(ChonkSpeciesDB.STATIC_SHINY_CHANCE - 0.50) < 0.0001
		and chonk_shiny_hits >= 150 and chonk_shiny_hits <= 250
		and GameState.SHINY_BASE_ODDS == 4096 and base_rolls == 1 and charm_rolls == 1 + GameState.SHINY_CHARM_EXTRA_ROLLS,
		"Static Chonk 2.0 rolls dedicated 50%% shiny chance (%d/%d = %.1f%%) while global base odds remain 1/4096" % [chonk_shiny_hits, CHONK_TRIALS, chonk_rate * 100.0]
	)

	# 5b. Thick Fat & Unaware
	def_b.ability = "thick_fat"
	var fire_mv: MoveVFXData = MoveDatabase.get_move("flamethrower")
	var ice_mv: MoveVFXData = MoveDatabase.get_move("ice_beam")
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

	# 6. ignores_evasion bypasses Ash Veil evasion penalty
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

	# 8. Cinnamoroll Front (96x96), Dedicated Shiny (96x96), Overworld 4-frame sheet (256x64), Sweet Strawberry icon, Shiny Palette & Paleodex #480
	var front_path: String = BW2SpriteAtlas.resolve_standalone_species_path("chonk_2_0")
	var tex: Texture2D = BW2SpriteAtlas.get_species_texture("chonk_2_0")
	var shiny_path: String = ShinyVisuals.get_shiny_sprite_path("chonk_2_0")
	var shiny_tex: Texture2D = ShinyVisuals.load_dedicated_shiny_texture("chonk_2_0")
	var ov_tex: Texture2D = load("res://assets/pokemon/chonk/chonk_2_0_overworld.png") as Texture2D
	var sb_icon_path: String = HD2DMenuIcons.get_item_icon_path("sweet_strawberry")
	_assert_ok(
		front_path == "res://assets/pokemon/chonk/chonk_2_0_front.png"
		and tex != null and tex.get_width() == 96 and tex.get_height() == 96,
		"BW2SpriteAtlas resolves dedicated 96x96 Cinnamoroll chonk_2_0_front.png",
		"path=%s size=%dx%d" % [front_path, tex.get_width() if tex != null else 0, tex.get_height() if tex != null else 0]
	)
	_assert_ok(
		shiny_path == "res://assets/pokemon/chonk/chonk_2_0_shiny.png"
		and shiny_tex != null and shiny_tex.get_width() == 96 and shiny_tex.get_height() == 96,
		"ShinyVisuals resolves dedicated 96x96 toasted-cinnamon chonk_2_0_shiny.png",
		"path=%s size=%dx%d" % [shiny_path, shiny_tex.get_width() if shiny_tex != null else 0, shiny_tex.get_height() if shiny_tex != null else 0]
	)
	_assert_ok(
		ov_tex != null and ov_tex.get_width() == 256 and ov_tex.get_height() == 64
		and not sb_icon_path.is_empty() and ResourceLoader.exists(sb_icon_path),
		"4-frame Overworld spritesheet (256x64) & Sweet Strawberry icon (24x24) load cleanly"
	)

	var shiny_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/shiny_palettes.json"))
	var shiny_pals: Dictionary = (shiny_parsed as Dictionary).get("palettes", {}) as Dictionary if shiny_parsed is Dictionary else {}
	var chonk_shiny: Dictionary = shiny_pals.get("chonk_2_0", {}) as Dictionary
	_assert_ok(
		str(chonk_shiny.get("shadow", "")).to_upper() == "#6B3E1E"
		and str(chonk_shiny.get("midtone", "")).to_upper() == "#E8B84B"
		and str(chonk_shiny.get("highlight", "")).to_upper() == "#FFF5D6",
		"Curated Toasted Cinnamon Shiny Palette matches [#6B3E1E, #E8B84B, #FFF5D6]"
	)

	var expected_lore := "A colossal, ancient creature that loves napping in cool breezes. It guards its prized strawberry fiercely and only wakes for the sweet melody of the Amber Flute."
	var found_dex_entry: Dictionary = {}
	for entry_v in GameState.get_basin_paleodex_catalog():
		var e: Dictionary = entry_v as Dictionary
		if str(e.get("id", "")) == "chonk_2_0":
			found_dex_entry = e
			break
	_assert_ok(
		not found_dex_entry.is_empty()
		and int(found_dex_entry.get("dex_no", 0)) == 480
		and str(found_dex_entry.get("species", "")) == "Cinnamon Roll Pokémon"
		and str(found_dex_entry.get("blurb", "")) == expected_lore,
		"Basin Paleodex registers #480 Chonk 2.0 (Cinnamon Roll Pokémon) with exact Amber Flute description"
	)

	# 9. BattleArena live boot with Normal & Shiny Chonk 2.0 + shiny_sparkle_chime.wav + Gold Cross/Star Particles
	MesozoicVFXManager.last_shiny_chime_telemetry.clear()
	MesozoicVFXManager.last_shiny_vfx_telemetry.clear()
	MesozoicVFXManager.reload_shiny_chime_sfx()
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("chonk_2_0", 50))
	GameState.pending_battle_context = {
		"mode": "wild",
		"species_id": "chonk_2_0",
		"level": 35,
		"ability": "gluttony",
		"held_item": "sweet_strawberry",
		"is_static": true,
		"is_shiny": true,
		"flag_on_capture": "chonk_2_0_caught",
		"source": "chonk_roadblock",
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
		pb != null and eb != null
		and pb.species_id == "chonk_2_0" and eb.species_id == "chonk_2_0"
		and eb.level == 35 and eb.ability == "gluttony"
		and eb.held_item == "sweet_strawberry" and eb.is_shiny,
		"BattleArena boots live Lv. 35 Shiny Chonk 2.0 (Gluttony + Sweet Strawberry) cleanly",
		"pb=%s eb=%s lv=%d ab=%s item=%s shiny=%s" % [
			pb.species_id if pb != null else "null",
			eb.species_id if eb != null else "null",
			eb.level if eb != null else -1,
			eb.ability if eb != null else "null",
			eb.held_item if eb != null else "null",
			str(eb.is_shiny) if eb != null else "false"
		]
	)
	var chime_path := str(MesozoicVFXManager.last_shiny_chime_telemetry.get("path", ""))
	var gold_emitter_ok := bool(MesozoicVFXManager.last_shiny_vfx_telemetry.get("gold_cross_emitter_spawned", false))
	var ring1_cnt := int(MesozoicVFXManager.last_shiny_vfx_telemetry.get("ring1_count", 0))
	var pb_eng: Variant = arena.get("pb_engine")
	var enemy_fighter: Node = null
	if pb_eng != null and "enemy_fighters" in pb_eng and not (pb_eng.get("enemy_fighters") as Array).is_empty():
		enemy_fighter = (pb_eng.get("enemy_fighters") as Array)[0] as Node
	var aura_gpu: Variant = enemy_fighter.get("_shiny_aura_gpu") if enemy_fighter != null else null
	_assert_ok(
		int(arena.get("shiny_entrances_triggered")) >= 1
		and chime_path.ends_with("shiny_sparkle_chime.wav")
		and gold_emitter_ok and ring1_cnt == 8
		and aura_gpu != null and bool(aura_gpu.get("emitting")),
		"Shiny Chonk BattleArena triggers shiny_sparkle_chime.wav & glittering gold cross/star 2D+3D emitters",
		"chime=%s gold_emitter=%s ring1=%d aura3d=%s" % [chime_path, str(gold_emitter_ok), ring1_cnt, str(aura_gpu != null)]
	)
	arena.queue_free()
	await get_tree().process_frame

	# 10. ChonkRoadblock.tscn + Route 1 mounting: Y-sort, 64x48 ellipse, contact shadow, sleeping -> Amber Flute waking -> battle + 3D mirror
	GameState.reset_for_new_game(false)
	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1 := r1_ps.instantiate()
	add_child(r1)
	await get_tree().process_frame
	await get_tree().process_frame
	var rb := r1.get_node_or_null("YSortEntities/ChonkRoadblock") as ChonkRoadblock
	var fl := r1.get_node_or_null("YSortEntities/AmberFluteShrineRoute1") as OverworldHomageEvent2D
	var rb_3d := r1.find_child("HD2DChonkRoadblock_ChonkRoadblock", true, false) as Node3D
	_assert_ok(
		rb != null and fl != null
		and rb.y_sort_enabled
		and rb.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and rb.get_current_animation() == "sleeping"
		and rb.get_roadblock_ellipse_size() == Vector2(64.0, 48.0)
		and rb.ground_shadow != null
		and rb.snore_particles != null and rb.snore_particles.emitting
		and rb_3d != null and rb_3d.visible,
		"Route 1 mounts Y-sorted ChonkRoadblock (64x48 ellipse, sleeping Zzz, contact shadow, 3D HD-2D mirror)",
		"anim=%s ellipse=%s 3d=%s" % [
			rb.get_current_animation() if rb != null else "null",
			str(rb.get_roadblock_ellipse_size()) if rb != null else "null",
			str(rb_3d != null and rb_3d.visible)
		]
	)
	if rb != null and fl != null:
		rb.perform_scene_change = false
		var blk := rb.interact(null, "accept")
		_assert_ok(
			bool(blk.get("blocked_by_flute", false)) and rb.get_current_animation() == "sleeping",
			"ChonkRoadblock stays sleeping with strawberry until player obtains Amber Flute"
		)
		fl.interact(null)
		var wake := rb.interact(null, "accept")
		var wpay: Dictionary = wake.get("payload", {}) as Dictionary
		_assert_ok(
			bool(wake.get("woke_chonk", false))
			and str(wake.get("animation", "")) == "waking"
			and not rb.snore_particles.emitting
			and str(wpay.get("species_id", "")) == "chonk_2_0"
			and int(wpay.get("level", 0)) == 35
			and str(wpay.get("held_item", "")) == "sweet_strawberry",
			"Playing Amber Flute triggers waking animation and launches Lv. 35 Chonk 2.0 (Sweet Strawberry) battle",
			"anim=%s sp=%s lv=%d item=%s" % [
				str(wake.get("animation", "")),
				str(wpay.get("species_id", "")),
				int(wpay.get("level", 0)),
				str(wpay.get("held_item", ""))
			]
		)
		GameState.resolve_battle_exit("catch", wpay, false)
		await get_tree().process_frame
		await get_tree().process_frame
		_assert_ok(
			GameState.sleeping_snorlax_resolved and not rb.visible and rb.blocker_shape.disabled and (rb_3d == null or not rb_3d.visible),
			"Resolving ChonkRoadblock clears both 2D/3D visuals and disables the 64x48 roadblock collider"
		)
	r1.queue_free()
	await get_tree().process_frame

	# 11. ChonkEncounter relocated to Ochrebasin still works with updated Cinnamoroll sprite & Gluttony/Sweet Strawberry
	GameState.reset_for_new_game(false)
	var ob_ps := load("res://scenes/overworld/ochrebasin.tscn") as PackedScene
	if ob_ps != null:
		var ob := ob_ps.instantiate()
		add_child(ob)
		await get_tree().process_frame
		await get_tree().process_frame
		var ob_chonk := ob.find_child("ChonkEncounterOchre", true, false) as ChonkEncounter
		var hd2d_bb := ob.find_child("HD2DChonk_ChonkEncounterOchre", true, false) as Node3D
		var chonk_sign := ob.find_child("ChonkNoticeSign", true, false) as DynamicLoreNPC
		_assert_ok(
			ob_chonk != null and ob_chonk.position == Vector2(606, 312) and hd2d_bb != null and hd2d_bb.visible and chonk_sign != null,
			"Ochrebasin mounts relocated ChonkEncounterOchre & NOTICE sign with live 3D HD-2D billboard"
		)
		ob.queue_free()
		await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("CHONK 2.0 VERIFICATION SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
