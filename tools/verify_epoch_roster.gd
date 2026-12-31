extends Node

var failures := 0

func _check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		if failures <= 40:
			printerr("[ROSTER] ", context)


func _ready() -> void:
	await get_tree().process_frame
	PortedDexLoader.ensure_loaded()
	var roster: Dictionary = {}
	for group in [GameState.SPECIES_LEARNSETS.keys(), GameState.ported_learnsets.keys(),
		TyranidSpeciesDB.get_all_species_ids(), AmbreeEvolutionDB.get_all_species_ids(),
		ElementalRegiDB.get_all_species_ids(), OriginalLegendariesDB.get_all_ids(),
		ExclusiveAnomaliesDB.get_all_ids(), OtterLineSpeciesDB.get_all_species_ids(),
		LegendaryFormManager.get_all_base_species_ids(), LegendaryFormManager.get_all_form_ids()]:
		for sid in group:
			roster[sid] = true
	var builds := 0
	for raw_id in roster:
		var sid := str(raw_id)
		var data := GameState.get_species_data(sid)
		var types: Array = data.get("types", [])
		var abilities := GameState.get_species_standard_abilities(sid)
		_check(not abilities.is_empty(), sid + " no ability")
		for ab in abilities:
			_check(not AbilityManager.get_ability_data(ab).is_empty(), sid + " ability " + ab)
		var learnset := GameState.get_species_learnset(sid)
		for entry in learnset:
			_check(MoveDatabase.has_move(str(entry.move_id)), sid + " unknown " + str(entry.move_id))
		for level in [1, 5, 9, 10, 16, 17, 24, 25, 33, 34, 55, 85, 100]:
			var moves := GameState.get_default_moves_for_level(sid, level)
			var cap := GameState._get_default_move_power_cap_for_level(level)
			var eligible_stab := false
			var has_stab := false
			var attack := false
			var msg := "%s Lv.%d %s" % [sid, level, moves]
			for e in learnset:
				if int(e.level) > level:
					continue
				var mid := str(e.move_id)
				if GameState._is_damaging_move_id(mid) and GameState._is_move_within_level_power_cap(mid, cap) and types.has(MoveDatabase.get_move(mid).element_type):
					eligible_stab = true
			_check(moves.size() >= 2 and moves.size() <= 4, "slots " + msg)
			for mid in moves:
				_check(moves.count(mid) == 1 and MoveDatabase.has_move(mid), "invalid " + msg)
				_check(GameState._is_move_within_level_power_cap(mid, cap), "power " + msg)
				if GameState._is_damaging_move_id(mid):
					attack = true
					has_stab = has_stab or types.has(MoveDatabase.get_move(mid).element_type)
			_check(attack and (has_stab or not eligible_stab), "coverage " + msg)
			builds += 1
		if TyranidSpeciesDB.is_tyranid(sid):
			var sig := TyranidSpeciesDB.get_signature_move(sid)
			if not sig.is_empty():
				_check(not GameState.get_default_moves_for_level(sid, 40).has(sig) and GameState.get_default_moves_for_level(sid, 70).has(sig), "signature " + sid)
	print("ROSTER SUMMARY: ", roster.size(), " species/forms, ", builds, " builds, ", failures, " failures")
	get_tree().quit(1 if failures else 0)
