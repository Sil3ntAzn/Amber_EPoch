extends "res://tools/dual_mode_human_stress_test.gd"

# Equal-level Standard fixtures, using only the level-up learnset, no items
# or boosts. This is independent of the Lv.100 stress party.
const Board = preload("res://scripts/expedition/journey.gd")
func _run_all() -> void:
	var bad := 0
	for style in _target_modes:
		_active_mode_tag = style
		_mode_reports[style] = {"pass":0,"fail":0,"trainers_beaten":0,"species_caught":0}
		GameState.reset_for_new_game(false,"user://qa_curve_"+style+".json")
		GameState.set_flag("starter_chosen",true,false)
		GameState.party.append(GameState.create_creature("kindlony",5))
		TrainerSettings.reset_controls_to_default(false)
		TrainerSettings.set_difficulty_mode("STANDARD",false)
		var matches := _collect_all_game_trainers()
		for id in ["meter","names","postbag"]:
			Board.put(id,2)
			matches.append({"ctx":Board.duel(id),"id":id,"category":"request"})
		var wins := 0
		var attempts := 0
		for match_info in matches:
			if match_info.category not in ["request","warden","elite_four","champion"]:
				continue
			var team: Array = match_info.ctx.get("party_roster",[])
			var level := 1
			for enemy in team:
				level = maxi(level,int(enemy.get("level",1)))
			if level<5:
				print("FAIL no opponents ",match_info.id)
				bad+=1
				continue
			GameState.party.clear()
			var lineup := ["gyarados","pyrodon","raichu","venusaur","golem","alakazam"]
			if level < 20: lineup = ["finnyx","oddish","psyduck","geodude","pidgey","pikachu"]
			elif level < 36: lineup = ["graveler","tidalyx","gloom","growlithe","pidgeotto","pikachu"]
			if level==30:lineup=["tidalyx","graveler","gloom","growlithe","pikachu","pidgeotto"]
			if level>=36:
				lineup = ["tidalyx","golem","alakazam","arcanine","raichu","venusaur"]
			for i in 6:
				GameState.party.append(GameState.create_creature(lineup[i],level))
			if style=="realtime":
				print("LOADOUT ",match_info.id," ",GameState.party.map(func(m):return [m.species_id,m.moves])," vs ",team.map(func(m):return [m.species_id,m.moves]))
			var a := await _spawn_arena(match_info.ctx,style)
			if a.pb_engine.auto_attacks_enabled or a.pb_engine.auto_guard_enabled or GameState.difficulty_mode!="STANDARD":
				bad+=1
				print("FAIL settings ",style)
			var response := await _fight_trainer_to_victory(a,style,match_info.id,attempts%2==0)
			var alive := 0
			for member in GameState.party:
				if member.hp>0:alive+=1
			print("CURVE ",style," ",match_info.id," Lv.",level," win=",response.won," steps=",response.steps," survivors=",alive,"/",GameState.party.size()," outcome=",a._battle_exit_outcome)
			if response.won:wins+=1
			if not a._battle_over:
				bad+=1
			attempts+=1
			await _despawn_arena(a)
		print("LEVELS ",style," ",wins,"/",attempts," victories")
		if attempts!=16:bad+=1
	_release_all_kbm()
	print("BALANCE scene or settings errors ",bad)
	get_tree().quit(1 if bad else 0)
