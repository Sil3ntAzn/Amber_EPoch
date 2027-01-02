extends Node
const Walk = preload("res://scripts/expedition/tour.gd")
const Journey = Walk.Logbook
const Book = Journey.Atlas
const Kit = preload("res://ui/field_kit.gd")
const Replay=preload("res://scripts/expedition/replay.gd")
var failures=0
var stops=0

func verify(ok,msg):
	if not ok:
		print("FAIL ",msg)
		failures+=1

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	call_deferred("test_all")

func test_all():
	GameState.reset_for_new_game(false)
	verify(Journey.lock("rattle","basalt_haven")!="","starter required")
	GameState.select_starter("finnyx",false)
	var guide=TownWalkerNPC.new()
	guide.name="BasaltNeighborNora"
	verify("Three knocks" in guide._night_mail(),"opening lead")
	verify(Journey.lock("rattle","basalt_haven")=="","first delivery")
	verify(Journey.lock("rattle","fernhollow")!="","correct station")
	verify(Journey.lock("postbag","tideglass_cove")!="","letter required")
	Journey.put("rattle",5)
	verify(Journey.lock("postbag","tideglass_cove").contains("5"),"five emblems")
	guide.name="TideglassPierSailor"
	verify("Five emblems" in guide._night_mail(),"pier lead")
	Journey.put("postbag",5)
	verify(Journey.lock("hush","tideglass_cove").contains("Open Court"),"court required")
	Journey.put("rattle",0)
	Journey.put("postbag",0)
	Journey.put("consent",1)
	var branch=Journey.signal_note("hush",1)
	Journey.put("consent",2)
	verify(branch!=Journey.signal_note("hush",1),"nursery reflects decision")
	Journey.put("consent",0)
	verify(not Journey.lock("strand","tideglass_cove").is_empty(),"story gate")
	verify(not Journey.lock("ranch","basalt_haven").is_empty(),"ranch gate")
	GameState.party=[GameState.create_creature("microrapt",71),GameState.create_creature("sapshell",67)]
	GameState.set_flag("hive_mind_master_emblem_obtained",true,false)
	GameState.set_flag("champion_defeated",true,false)
	for t in GameState.APEX_TRIALS: GameState.cleared_apex_trials.append(t.trial_id)
	QuestManager.complete_quest("side_last_ferry",false)
	for page in Kit.Book:
		verify(Journey.menu(page,"fernhollow").size()>0,page)
	var codes=[]
	for id in Book.SPANS+Book.TOWNS+Book.ODD+["prints"]+Book.MAINLAND+Book.SIGNAL:
		var shards=GameState.relic_shards
		var s=Book.SITES[id]
		verify(Journey.lock(id,s[1])=="",id+" "+Journey.lock(id,s[1]))
		var route=Walk.Stage.new()
		route.layout(id)
		for link in route.segments:
			for k in 81:verify(route.can_walk(link[0].lerp(link[1],k/80.0)),id+" blocked")
		route.free()
		for j in 5:
			var row=s[5][j]
			if row.size()>3 and row[3]=="dial":
				var code=row[4]
				verify(code.size()==3 and not codes.has(code),id+" dial combination")
				for pos in code:verify(pos in range(4),id+" unreachable dial")
				codes.append(code)
			var duel=Journey.duel(id)
			if duel:
				if id=="treaty" and j==2:
					verify(duel.dialogue_encounter_id=="rival_open_court","rival has Open Court dialogue")
				verify(Journey.advance(id,j)=="",id+" skipped fight")
				for m in duel.party_roster:
					verify(not GameState.get_species_data(m.species_id).is_empty() and m.moves.size()>0,m.species_id)
				GameState.mark_trainer_defeated(duel.trainer_id,false)
				Journey.win(duel)
			else:
				verify(Journey.advance(id,j)!="",id+" step "+str(j))
			verify(Journey.step(id)==j+1,id+" progress "+str(j))
			stops+=1
		var prize=GameState.wallet
		verify(Journey.done(id) and Journey.advance(id,4)=="" and GameState.wallet==prize,id+" duplicate reward")
		if id=="hush":verify(GameState.relic_shards==shards+5,"shards once")
	verify("hatchlings" in guide._night_mail(),"homecoming")
	guide.free()
	for k in 6:
		verify(Journey.upgrade(k) and not Journey.upgrade(k),"project "+str(k))
	for id in Journey.WILD:
		for who in Journey.WILD[id]:
			verify(not GameState.get_species_data(who).is_empty(),"wild species "+who)
	for i in 4:
		var ctx=Journey.defence()
		verify(ctx.party_roster.size()==6,"defence team")
		if i==3:
			verify(ctx.dialogue_encounter_id=="rival_title_defence","rival has title defence dialogue")
		Journey.win(ctx)
		Journey.win(ctx)
		verify(Journey.value("wins")==i+1,"title defence")
	for mon in Journey.FORMS:
		GameState.party[0]=GameState.create_creature(mon,40)
		print("CHECK Growth ",mon," -> ",GameState.get_species_evolution_entry(mon).get("into","")," : ",Journey.growth())
		verify(GameState.party[0].species_id==Journey.FORMS[mon],"growth "+mon)
	GameState.save_game()
	GameState.reset_for_new_game(false)
	verify(not Journey.done("strand"),"new adventure")
	verify(GameState.load_game() and Journey.done("hush") and Journey.done("treaty") and int(Journey.value("wins"))==4,"save roundtrip")
	var arena_scene=load("res://scenes/arena_battle.tscn")
	var rival_ctx=Journey.trainer("defence3","Rory",["velorix"],75,"royal","")
	for classic in [true,false]:
		GameState.party=[GameState.create_creature("spinosurge",79),GameState.create_creature("pteravolt",78)]
		Journey.put("rules",2)
		TrainerSettings.set_battle_style("turn_based" if classic else "realtime",false)
		var lead=GameState.party[0].duplicate(true)
		GameState.pending_battle_context=Journey.defence()
		var arena=arena_scene.instantiate()
		arena.show_level_up_ui=false
		arena.blackout_perform_scene_change=false
		arena.perform_exit_scene_change=false
		add_child(arena)
		for j in 6:await get_tree().process_frame
		verify(arena.player_battler.level==50 and arena.enemy_battler.level==50,"level match")
		var reserve=GameState.party[1].duplicate(true)
		var actor=arena.player_battler
		var view=actor.exhibition_member(reserve)
		verify(view.level==50 and reserve.level==78 and view.max_hp<reserve.max_hp,"bench uses temporary level")
		if not classic:
			verify(arena.battle_controller.request_manual_switch(true,1),"manual tag")
			verify(arena.get_match_telemetry_summary().tag_ins==1,"one tag on manual switch")
			actor.sync_from_party(0)
		actor.hp=0
		actor._sync_hp_to_party()
		actor.sync_from_party(1)
		actor.hp=1
		actor._sync_hp_to_party()
		arena._restore_simulated_vitals_if_needed()
		var expected := "rival_title_defence" if classic else "rival_open_court"
		if not classic: rival_ctx=Journey.trainer("treaty2","Rory",["spinosurge"],81,"royal","")
		arena._load_battle_dialogue_for_context(rival_ctx)
		verify(arena._battle_dialogue_id==expected and arena._battle_dialogue_entry.speaker==GameState.get_rival_name(),"rival dialogue "+expected)
		verify(not arena.last_battle_dialogue_lines.is_empty() and not "shop window" in str(arena.last_battle_dialogue_lines),"rival opening "+expected)
		# Contact damage can arrive on the same tick as the victory callback.
		actor._sync_hp_to_party()
		verify(GameState.party[1].hp==reserve.hp and GameState.party[0].hp==lead.hp,"late damage cannot escape exhibition")
		var hit=arena.player_battler.moves[0]
		arena._remember_hit(true,hit,37)
		arena._close_record(true)
		verify(Journey.value("bouts",[]).size()>0,"recorded")
		arena.queue_free()
		for j in 4:await get_tree().process_frame
		verify(GameState.party[0].level==lead.level and GameState.party[0].hp==lead.hp,"restore")
	print("RESULT %d stops, %d failures"%[stops,failures])
	get_tree().quit(1 if failures else 0)
