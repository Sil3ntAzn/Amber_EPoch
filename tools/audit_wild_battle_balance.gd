extends Node

## Wild Battle Balance & One-Shot Diagnostic Audit
## Simulates every wild species (original, ported, nocturnal, weather, shaking grass)
## in every habitat against appropriately-leveled player starters (Kindlony, Finnyx, Cycylo)
## using the REAL ArenaBattler._calculate_move_damage() formula!

const ZONE_BENCHMARKS: Array[Dictionary] = [
	{ "zone": "fernhollow",     "hab": "fernhollow_camp", "p_lv": 5,  "p_species": ["kindlony", "finnyx", "cycylo"] },
	{ "zone": "route_1",        "hab": "cycad_trail",     "p_lv": 5,  "p_species": ["kindlony", "finnyx", "cycylo"] },
	{ "zone": "ochrebasin",     "hab": "amber_marsh",     "p_lv": 8,  "p_species": ["kindlony", "finnyx", "cycylo"] },
	{ "zone": "tideglass_cove", "hab": "tidepool_coast",  "p_lv": 14, "p_species": ["kindlony", "finnyx", "cycylo"] },
	{ "zone": "fernwood_canopy","hab": "sunlit_canopy",   "p_lv": 18, "p_species": ["pyrodon", "tidalyx", "verdalo"] },
	{ "zone": "caldera_flats",  "hab": "basalt_caldera",  "p_lv": 23, "p_species": ["pyrodon", "tidalyx", "verdalo"] },
	{ "zone": "stormcrest_highlands", "hab": "obsidian_peak", "p_lv": 36, "p_species": ["pyrodon", "tidalyx", "verdalo"] },
]


func _ready() -> void:
	call_deferred("_run_audit")


func _make_battler(mon: Dictionary, is_p: bool) -> ArenaBattler:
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
	return b


func _run_audit() -> void:
	PortedDexLoader.ensure_loaded()
	GameState.reset_new_game()
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	GameState.active_battle_overworld_weather = "clear"

	print("=== WILD BATTLE BALANCE & ONE-SHOT AUDIT (STANDARD DIFFICULTY) ===")
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_STANDARD, false)
	var total_neutral_ohkos: int = 0
	var early_se_ohkos: int = 0
	var total_checks_failed: int = 0

	# Verify DifficultyManager keeps Trainer/Boss scaling intact while pacing standard wilds
	var std_boss := DifficultyManager.get_enemy_damage_multiplier(true, false)
	var std_wild := DifficultyManager.get_enemy_damage_multiplier(false, true)
	var lv5_scale := DifficultyManager.get_wild_level_damage_scale(5)
	var lv20_scale := DifficultyManager.get_wild_level_damage_scale(20)
	print("  Difficulty multipliers: STANDARD boss=%.2f wild=%.2f | wild Lv.5 scale=%.2f, Lv.20 scale=%.2f" % [
		std_boss, std_wild, lv5_scale, lv20_scale
	])
	if not is_equal_approx(std_boss, 1.0) or std_wild >= 0.90 or lv5_scale >= 0.90 or not is_equal_approx(lv20_scale, 1.0):
		push_error("[FAIL] DifficultyManager wild/boss multipliers out of expected range!")
		total_checks_failed += 1

	for zb in ZONE_BENCHMARKS:
		var zone_id: String = zb["zone"]
		var hab_id: String = zb["hab"]
		var p_lv: int = int(zb["p_lv"])
		var p_list: Array = zb["p_species"]

		# Build player battlers at benchmark level
		var p_battlers: Array[ArenaBattler] = []
		for psp in p_list:
			var pm := GameState.create_creature(psp, p_lv, "hardy")
			p_battlers.append(_make_battler(pm, true))

		# Collect all actually reachable wild species + max level in this zone (Day, Night, Route ported pool, Weather, Shaking Grass)
		var candidates: Dictionary = {} # sp_id -> { "max_lv": int, "src": String }
		for hr in [12.0, 22.0]:
			var tag := "day" if hr < 18.0 else "night"
			var pool := HabitatEncounterTables.get_effective_habitat_pool(hab_id, hr)
			for e in pool:
				var sid := str(e["species_id"]).to_lower()
				var mlv := int(e.get("max_lvl", p_lv))
				if not candidates.has(sid) or mlv > int(candidates[sid]["max_lv"]):
					candidates[sid] = { "max_lv": mlv, "src": tag }
			var lv_bounds := HabitatEncounterTables._compute_pool_level_bounds(pool, p_lv, p_lv + 1)
			# Also include route_encounters.json ported species!
			for rsid in HabitatEncounterTables.get_route_encounter_pool_for_zone(zone_id, hab_id):
				if not candidates.has(rsid) or lv_bounds.y > int(candidates[rsid]["max_lv"]):
					candidates[rsid] = { "max_lv": lv_bounds.y, "src": "route_pool" }
			# Weather exclusives (matching live lv_bounds.y >= 12 gate for signature apexes!)
			for w_id in HabitatEncounterTables.WEATHER_EXCLUSIVE_ENCOUNTERS.keys():
				var ws: Dictionary = HabitatEncounterTables.WEATHER_EXCLUSIVE_ENCOUNTERS[w_id]
				if lv_bounds.y >= 12:
					var esp := str(ws["species_id"]).to_lower()
					if not candidates.has(esp):
						candidates[esp] = { "max_lv": lv_bounds.y, "src": "weather:" + w_id }
				for csp in (ws.get("canon_species", []) as Array):
					var cs := str(csp).to_lower()
					if not candidates.has(cs):
						candidates[cs] = { "max_lv": lv_bounds.y, "src": "weather:" + w_id }
			# Shaking grass (matching live is_early_zone gate!)
			if hab_id in ["fernhollow_camp", "cycad_trail", "amber_marsh"]:
				var is_early_sg := lv_bounds.y <= 10
				for sg in HabitatEncounterTables.SHAKING_GRASS_PHENOMENON_POOL:
					var sg_id := str(sg["species_id"]).to_lower()
					if is_early_sg and sg_id in ["gildodon", "archaoplume", "velorix"]:
						continue
					var sg_lv := lv_bounds.y if is_early_sg else (lv_bounds.y + 1)
					if not candidates.has(sg_id) or sg_lv > int(candidates[sg_id]["max_lv"]):
						candidates[sg_id] = { "max_lv": sg_lv, "src": "shaking_grass" }

		# Apply live PBRankedArenaEngine standard-wild damage scaling (including Grassy Terrain check on Route 1!)
		var wild_scale := DifficultyManager.get_enemy_damage_multiplier(false, true) * DifficultyManager.get_wild_level_damage_scale(p_lv)
		if hab_id in ["fernhollow_camp", "cycad_trail"]:
			GameState.set_terrain(GameState.Terrain.GRASSY, 60.0)
		else:
			GameState.set_terrain(GameState.Terrain.NONE, 0.0)

		print("\n--- ZONE: %s (%s) | Player Lv.%d (%s HP=%d..%d) | wild_scale=%.3f ---" % [
			zone_id, hab_id, p_lv, str(p_list),
			p_battlers[0].max_hp, p_battlers[p_battlers.size() - 1].max_hp, wild_scale
		])
		var neutral_ohkos: Array[String] = []
		var se_ohkos: Array[String] = []
		var heavy_2hkos: Array[String] = []
		for sid in candidates.keys():
			var cinfo: Dictionary = candidates[sid]
			var elv: int = int(cinfo["max_lv"])
			var src: String = str(cinfo["src"])
			var emon := GameState.create_creature(sid, elv, "hardy")
			var eb := _make_battler(emon, false)
			var moves: Array = emon.get("moves", [])
			var sp_meta := GameState.get_species_data(sid)
			var bs: Dictionary = sp_meta.get("base_stats", {})
			var bst := int(bs.get("hp", 0)) + int(bs.get("atk", 0)) + int(bs.get("def", 0)) + int(bs.get("sp_atk", 0)) + int(bs.get("sp_def", 0)) + int(bs.get("spd", 0))
			for mraw in moves:
				var mv := MoveDatabase.get_move(str(mraw))
				if mv == null or mv.category == MoveVFXData.Category.STATUS or mv.power <= 0:
					continue
				for pb in p_battlers:
					var eff := eb.get_type_effectiveness(eb.get_effective_move_type(mv), pb)
					var raw_dmg := eb._calculate_move_damage(mv, pb, false, eff)
					var raw_crit := eb._calculate_move_damage(mv, pb, true, eff)
					var dmg := maxi(1, int(round(float(raw_dmg) * wild_scale)))
					var crit_dmg := maxi(1, int(round(float(raw_crit) * wild_scale)))
					var pct := float(dmg) / float(maxi(1, pb.max_hp)) * 100.0
					var cpct := float(crit_dmg) / float(maxi(1, pb.max_hp)) * 100.0
					if dmg >= pb.max_hp:
						var msg := "  [OHKO %.0f%%] %s Lv.%d (%s BST=%d) %s (BP=%d) -> %s Lv.%d: %d/%d HP (eff=%.1fx)" % [
							pct, sid, elv, src, bst, mv.move_id, mv.power, pb.species_id, pb.level, dmg, pb.max_hp, eff
						]
						if eff <= 1.0:
							neutral_ohkos.append(msg)
						else:
							se_ohkos.append(msg)
					elif crit_dmg >= pb.max_hp and eff <= 1.0 and pct >= 65.0:
						heavy_2hkos.append("  [CRIT-OHKO / %.0f%% norm, %.0f%% crit] %s Lv.%d (%s BST=%d) %s (BP=%d) -> %s: %d/%d HP" % [
							pct, cpct, sid, elv, src, bst, mv.move_id, mv.power, pb.species_id, dmg, pb.max_hp
						])
			eb.queue_free()
		for pb in p_battlers:
			pb.queue_free()
		total_neutral_ohkos += neutral_ohkos.size()
		if zone_id in ["fernhollow", "route_1", "ochrebasin"]:
			early_se_ohkos += se_ohkos.size()
		print("  NEUTRAL ONE-SHOTS (%d):" % neutral_ohkos.size())
		for s in neutral_ohkos:
			print(s)
		print("  SUPER-EFFECTIVE ONE-SHOTS (%d):" % se_ohkos.size())
		for s in se_ohkos:
			print(s)
		print("  NEAR-OHKO (>=65%% neutral, crit OHKO) (%d):" % heavy_2hkos.size())
		for s in heavy_2hkos.slice(0, 12):
			print(s)

	GameState.set_terrain(GameState.Terrain.NONE, 0.0)
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	# Also verify live PBRankedArenaEngine._apply_attack_hit actually applies wild pacing (not boss)
	var eng := PBRankedArenaEngine.new()
	add_child(eng)
	var p_m := GameState.create_creature("kindlony", 5, "hardy")
	var e_m := GameState.create_creature("pidgey", 5, "hardy")
	var p_b := _make_battler(p_m, true)
	var e_b := _make_battler(e_m, false)
	eng.setup_format_match([p_b], [e_b], PBRankedArenaEngine.BattleFormat.SINGLES_1V1, 240.0, [], [], true)
	eng.set_enemy_ai_profile(BossAIProfile.create_for_tier(BossAIProfile.Tier.WILD_INSTINCT))
	var quick_mv := MoveDatabase.get_move("quick_attack")
	var p_hp_before := p_b.hp
	eng._apply_attack_hit(eng.get_targeted_enemy_fighter(), eng.get_focused_player_fighter(), {
		"uid": 99901, "move": quick_mv, "dir": Vector2.LEFT, "unblockable": false,
	}, 1.0, false)
	var live_dmg := p_hp_before - p_b.hp
	print("\n  Live Engine Wild Hit Check: Lv.5 Pidgey Quick Attack -> Lv.5 Kindlony: %d/%d HP (%.0f%%)" % [
		live_dmg, p_b.max_hp, float(live_dmg) / float(maxi(1, p_b.max_hp)) * 100.0
	])
	if live_dmg <= 0 or live_dmg >= int(ceil(float(p_b.max_hp) * 0.45)):
		push_error("[FAIL] Live wild Quick Attack damage out of fair range: %d/%d HP" % [live_dmg, p_b.max_hp])
		total_checks_failed += 1
	eng.queue_free()
	p_b.queue_free()
	e_b.queue_free()

	# Also check player Lv.5 vs Wild Lv.5 survivability & default movesets in Route 1!
	print("\n=== CHECKING DEFAULT MOVESETS OF ROUTE 1-2 SPECIES AT LV.5 ===")
	for sp_chk in ["kindlony", "finnyx", "cycylo", "microrapt", "sapshell", "trilobug", "archaoplume", "amberglow", "pidgey", "rattata", "tyrunt", "sandshrew", "zubat", "gastly", "ashenmaw", "monsoodon", "fulgurops", "gildodon", "velorix", "eevee", "teddiursa", "aipom", "pidgeotto", "taillow", "spearow", "doduo"]:
		var m := GameState.create_creature(sp_chk, 5, "hardy")
		var m_str: Array[String] = []
		for mv_id in m.get("moves", []):
			var mv_d := MoveDatabase.get_move(str(mv_id))
			m_str.append("%s(%d)" % [str(mv_id), mv_d.power if mv_d != null else -1])
		print("  Lv.5 %-13s HP=%2d Atk=%2d Def=%2d SpA=%2d SpD=%2d Spd=%2d ab=%-14s | moves=%s" % [
			sp_chk, int(m["max_hp"]), int(m["atk"]), int(m["def"]), int(m["sp_atk"]), int(m["sp_def"]), int(m["spd"]), str(m.get("ability", "")), ", ".join(m_str)
		])

	print("\n=== SUMMARY: neutral_ohkos=%d | early_se_ohkos=%d | extra_failures=%d ===" % [
		total_neutral_ohkos, early_se_ohkos, total_checks_failed
	])
	var exit_code := 0 if (total_neutral_ohkos == 0 and early_se_ohkos == 0 and total_checks_failed == 0) else 1
	get_tree().quit(exit_code)
