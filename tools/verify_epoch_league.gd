extends Node

const League := preload("res://scripts/hd2d/league_stages.gd")
const Venue := preload("res://scripts/hd2d/battle_venue.gd")
var errors := 0
var checks := 0


func verify(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAILED: ", note)


func _ready() -> void:
	call_deferred("_run")


func _wait(frames: int) -> void:
	for n in frames:
		await get_tree().process_frame


func _shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(576,360,Image.INTERPOLATE_NEAREST)
	verify(img.save_png("user://league_" + label + ".png") == OK, "capture " + label)


func _room(path: String, label: String) -> void:
	var room := (load(path) as PackedScene).instantiate()
	add_child(room)
	await _wait(10)
	if label == "approach":
		# Frame the facade from the approach road for the visual regression.
		var host := room as OverworldZone2D
		host.player.global_position = Vector2(368, 192)
	elif room is EpochCouncilChamber:
		room.player.global_position = Vector2(0, 30)
	await _wait(64)
	verify(room.find_child("AmmoniteClock",true,false) != null, "clock " + label)
	await _shot(label)
	if room is EpochCitadelHub:
		verify(room.room_size.x >= 560 and room.room_size.y >= 400, "Citadel floor space")
		verify(room.central_elevator.position.y < -120, "Lift is beyond the shell")
		for portal in room.chamber_portals.values():
			verify(absf(portal.position.x) > 150 and absf(portal.position.y) >= 60, "Clear central aisle")
		for view in [Vector2.ZERO, Vector2(-172, -70), Vector2(114, 168), Vector2(0, -110)]:
			room.player.global_position = view
			await _wait(55)
			await _shot("hall_%d_%d" % [view.x, view.y])
	room.queue_free()
	await _wait(5)


func _run() -> void:
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("pyrodon",75))
	GameState.set_flag("battle_tutorial_complete",true,false)
	GameState.set_flag("battle_tutorial_completed",true,false)
	TrainerSettings.set_battle_style("turn_based",false)
	await _room("res://scenes/overworld/epoch_citadel_approach.tscn","approach")
	await _room("res://overworld/epoch_citadel_hub.tscn","hub")
	verify(Venue.choose({"arena_theme":"kpg_crater","_inherited_arena_theme":true},"kpg_central_spire")[0]=="summit","summit overrides inherited habitat")
	verify(Venue.choose({"arena_theme":"kpg_crater"},"kpg_central_spire").is_empty(),"explicit arena preserved")
	var aces := []
	var fields := []
	var start_bag := GameState.bag.duplicate(true)
	var start_party := GameState.party.duplicate(true)
	for key: String in League.SEATS:
		var champion := key == "champion"
		var roster: Array[Dictionary] = []
		var nameplate := "Champion Rory"
		if champion:
			var obs := ApexObservatory.new()
			for starter in ["kindlony", "cycylo", "finnyx"]:
				GameState.rival_starter_id = starter
				roster = obs.build_champion_vex_roster()
				verify(roster.back().species_id == {"kindlony":"pyrodon","finnyx":"tidalyx","cycylo":"verdalo"}[starter],"ace " + starter)
			obs.free()
			await _room("res://overworld/apex_observatory.tscn",key)
		else:
			var chamber := EpochCouncilChamber.new()
			chamber.councilor_id = key
			roster = chamber.build_councilor_roster()
			nameplate = chamber.DEFAULT_COUNCIL_CONFIGS[key].name
			chamber.free()
			await _room("res://overworld/chambers/council_%s.tscn" % key,key)
		verify(roster.size() == (6 if champion else 4),key+" team size")
		verify(roster.filter(func(m):return bool(m.get("is_fused",false))).size()==1,key+" one fusion")
		if key == "petra":
			verify(roster[1].species_id == "torterra" and roster[1].moves.has("giga_drain"), "Fault Vault has an answer to a Water sweep")
		var ace: Dictionary = roster.back()
		var fusion: Dictionary = roster[-2]
		verify(not aces.has(ace.species_id) and ace.league_role == "ace",key+" distinct ace")
		aces.append(ace.species_id)
		verify(ace.level > fusion.level and fusion.level >= roster[0].level,key+" level curve")
		verify(fusion.is_fused and FusionSpriteBuilder.is_jurassic_pair(fusion.head_id,fusion.body_id),key+" artwork")
		print("PAIR ",key," ",fusion.display_name," ",fusion.types," ",fusion.ability," ACE ",ace.display_name)
		for mon in roster:
			var learned: Array = mon.get("learned_moves",[])
			verify(not str(mon.ability).is_empty() and mon.moves.size()==4 and mon.hp > 0, key+" stats "+mon.species_id)
			for move in mon.moves:
				verify(MoveDatabase.has_move(move) and GameState.move_training_level(move) <= mon.level and learned.has(move), key+" "+mon.species_id+" "+move)
		var ctx := {"mode":"trainer", "trainer_name":nameplate, "trainer_id":"champion_vex" if champion else "council_"+key,
			"is_champion_battle":champion,"is_epoch_council":not champion,"party_roster":[fusion,ace],"habitat_id":"obsidian_peak"}
		League.set_stage(ctx,key)
		var ai := BossAIProfile.resolve_for_context(ctx)
		verify(ai.tier == (BossAIProfile.Tier.SUPERBOSS_APEX if champion else BossAIProfile.Tier.WARDEN_TACTICAL), key+" real-time strategy")
		if champion:
			verify(ai.saves_primal_for_ace and ai.allows_tactical_swap, "Champion strategy")
		verify(not fields.has(ctx.field_effect_id),key+" distinct field")
		fields.append(ctx.field_effect_id)
		GameState.pending_battle_context = ctx.duplicate(true)
		var battle := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
		battle.perform_exit_scene_change = false
		add_child(battle)
		await _wait(148)
		verify(battle.hd2d_stage.active_enemy_trainer_role == League.ROLES[key],key+" trainer likeness")
		verify(battle.hd2d_stage.location_set=="league_"+key,key+" physical arena")
		verify(battle.enemy_battler.types == fusion.types and battle.enemy_battler.display_name == fusion.display_name,key+" fusion loaded")
		verify(FieldEffectManager.active_field_id == ctx.field_effect_id,key+" field rules")
		await _shot(key+"_battle")
		battle.queue_free()
		await _wait(5)
	verify(start_bag == GameState.bag and GameState.party.size()==start_party.size(),"trainer creation leaves bag and team intact")
	GameState.party[0].hp = 1
	var result := GameState.complete_champion_run(false)
	verify(result.record.party_snapshot[0].hp == 1 and GameState.party[0].hp == GameState.party[0].max_hp,"Hall records final HP before healing")
	var interrupted := GameState.to_save_dict()
	interrupted["last_saved_scene_path"] = "res://overworld/apex_observatory.tscn"
	interrupted["autosave_reason"] = "party_healed"
	interrupted["is_prime_sovereign"] = false
	interrupted["story_flags"][GameState.StoryFlags.CHAMPION_VEX_DEFEATED] = true
	var records := GameState.hall_of_epochs_records.size()
	GameState.from_save_dict(interrupted)
	verify(GameState.pending_completed_trial_id == "resume_champion_ceremony", "Recover interrupted ceremony")
	var finish := GameState.complete_champion_run(false, true)
	verify(GameState.is_prime_sovereign and GameState.hall_of_epochs_records.size() == records and finish.record.party_snapshot[0].hp == 1, "Recovery keeps one original Hall record")
	print("LEAGUE SUMMARY ", checks, " checks, ", errors, " errors")
	get_tree().quit(1 if errors else 0)
