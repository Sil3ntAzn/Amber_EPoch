extends "res://tools/dual_mode_human_stress_test.gd"
## Start with travel permissions in an isolated profile. Walk every leg with
## key events. Never write a station, answer, quest stamp or battle result.
const Tour = preload("res://scripts/expedition/tour.gd")
const J = Tour.Logbook
const A = J.Atlas
var route_result := {}
var legs := 0
var fights := 0

func _travel(tour, id):
	route_result = await tour.visit(self,id)

func _walk(tour, target: Vector2) -> bool:
	var keys := [KEY_A,KEY_D,KEY_W,KEY_S]
	var held := [false,false,false,false]
	var origin: Vector2=tour.pos
	_key_press(KEY_SHIFT)
	for frame in 450:
		var guide := Geometry2D.get_closest_point_to_segment(tour.pos,origin,target)
		var delta: Vector2 = guide.move_toward(target,.66)-tour.pos
		if tour.pos.distance_to(target) < .33:
			break
		var directions := [delta.x < -.16,delta.x > .16,delta.y < -.16,delta.y > .16]
		# Follow diagonals proportionally rather than walking off a bend.
		if absf(delta.x)>absf(delta.y)*1.35:
			directions[2]=false
			directions[3]=false
		elif absf(delta.y)>absf(delta.x)*1.35:
			directions[0]=false
			directions[1]=false
		for i in 4:
			if held[i] != directions[i]:
				if directions[i]:_key_press(keys[i])
				else:_key_release(keys[i])
				held[i]=directions[i]
		await _tick(1)
	for key in keys:_key_release(key)
	_key_release(KEY_SHIFT)
	await _tick(2)
	return tour.pos.distance_to(target)<1.9

func _run_all() -> void:
	_active_mode_tag="REALTIME"
	_mode_reports[_active_mode_tag]={"pass":0,"fail":0}
	GameState.reset_for_new_game(false)
	GameState.select_starter("finnyx",false)
	GameState.set_flag("champion_defeated",true,false)
	GameState.set_flag("hive_mind_master_emblem_obtained",true,false)
	for t in GameState.APEX_TRIALS:GameState.cleared_apex_trials.append(t.trial_id)
	QuestManager.complete_quest("side_last_ferry",false)
	TrainerSettings.set_difficulty_mode("STANDARD",false)
	TrainerSettings.set_auto_attacks_enabled(false)
	TrainerSettings.set_auto_guard_enabled(false)
	_build_stress_squad_and_bag()
	GameState.party[4]=GameState.create_creature("tidalyx",75)
	GameState.bag["dna_splicer"]=3
	var fusion=GameState.fuse_party_members(2,3,"badass",0,false)
	if not fusion.ok:
		print("FAIL fusion ",fusion.reason)
		get_tree().quit(1)
		return
	var errors := 0
	for id in A.REQUESTS+A.SPANS+A.TOWNS+A.ODD+["prints"]+A.MAINLAND+A.SIGNAL:
		var site = A.SITES[id]
		var gate=J.lock(id,site[1])
		if gate:
			print("FAIL gate ",id," ",gate)
			errors+=1
			continue
		var tour
		for i in 5:
			if not is_instance_valid(tour):
				route_result={}
				tour=Tour.new()
				_travel(tour,id)
				await _tick(4)
			if tour.mode=="talk":await _key_tap(KEY_E)
			var dest: Vector2=tour.land.stops[i+1]
			if not await _walk(tour,dest):
				print("FAIL walking ",id," ",i," ",tour.pos," -> ",dest)
				break
			await _key_tap(KEY_E)
			if tour.mode=="dial":
				for j in 3:
					for attempt in 4:
						if tour.puzzle==tour.locks[tour.tooth]:break
						await _key_tap(KEY_W)
					await _key_tap(KEY_E)
			elif tour.mode=="echo":
				await _tick(110)
				for note in tour.locks.duplicate():
					await _key_tap(KEY_A if note==0 else KEY_D)
			elif tour.mode=="choice":
				await _key_tap(KEY_E)
			elif tour.mode=="fight":
				await _key_tap(KEY_E)
				await _tick(3)
				if route_result.is_empty():
					print("FAIL no encounter ",id)
					break
				_heal_squad_full()
				var arena := await _spawn_arena(route_result,"realtime")
				var res := await _fight_trainer_to_victory(arena,"realtime",id,true)
				await _tick(8)
				print("BATTLE ",id," ",res.won," ",J.step(id))
				await _despawn_arena(arena)
				if res.won:fights+=1
			if J.step(id)!=i+1:
				print("FAIL station ",id," ",i," ",tour.mode if is_instance_valid(tour) else "exit")
				break
			legs+=1
		if is_instance_valid(tour):
			if tour.mode!="walk":await _key_tap(KEY_ESCAPE)
			await _key_tap(KEY_ESCAPE)
			await _tick(2)
		print("WALK ",id," ",J.step(id)," / 5")
		if not J.done(id):errors+=1
	print("SHORE ",legs," legs, ",fights," real-time battles, ",errors," unfinished")
	get_tree().quit(1 if errors else 0)
