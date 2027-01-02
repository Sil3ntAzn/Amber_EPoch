extends "res://tools/capture_dioramas.gd"

# Execute in a separate player profile. A few rooms have entry autosaves.
const Services = preload("res://scripts/hd2d/service_plan.gd")
const Branches = preload("res://scripts/hd2d/branch_exhibits.gd")

func capture():
	var flags := OS.get_cmdline_user_args()
	var mode := str(flags[0]) if flags.size() else "districts"
	if mode not in ["horizons","study","near","sanctuaries","sample","districts","before","fronts"]:
		get_tree().quit(1)
		return
	output_dir = "res://.godot/" + mode + "108/"
	DirAccess.make_dir_recursive_absolute(output_dir+"screens")
	DirAccess.make_dir_recursive_absolute(output_dir+"small")
	printout=FileAccess.open(output_dir+"rooms.jsonl",FileAccess.WRITE)
	GameState.reset_for_new_game(false)
	GameState.set_flag("starter_chosen",true,false)
	GameState.add_caught_creature(GameState.create_creature("kindlony",28),false)
	for t in GameState.APEX_TRIALS: GameState.cleared_apex_trials.append(t.trial_id)
	GameState.set_flag("epoch_citadel_unlocked",true,false)
	TimeOfDayManager.is_paused=true
	TimeOfDayManager.set_world_time(11.5,true)
	WeatherManager.set_weather("clear",true)
	await wait(16)
	if mode in ["horizons","study","near"]:
		var ids = CanonDomainAssembler.load_all_domain_blueprints().keys()
		if mode != "horizons":
			ids = ["ho_oh","latias","celebi","kyogre","regice","rayquaza","groudon","articuno","zekrom","mewtwo","darkrai","kubfu","arceus","moltres","terrakion","solgaleo","shaymin_land","silvally","entei","zapdos"]
		for id in ids:
			GameState.pending_legendary_id=id
			var sc := "res://scenes/overworld/CanonLegendaryDomain.tscn"
			var s = load(sc).instantiate()
			add_child(s)
			await wait(20)
			if mode=="near":
				var pos = s.terrain.banks(1.0)
				s._player_pos=Vector3((pos.x+pos.y)*.5,s.terrain.elevation(1.),1.)
				s.player_actor.position=s._player_pos
				s._check_stepping_tile_materialization()
				s._update_camera_follow(1.)
				await wait(48)
			await take("Approach" if mode=="near" else "Domain",id,sc)
			await dispose(s)
	elif mode == "sanctuaries":
		for file in DirAccess.get_files_at("res://overworld/sanctuaries"):
			if file.ends_with(".tscn"):
				await room("Sanctuary",file.get_basename(),"res://overworld/sanctuaries/"+file)
	else:
		var ids = Services.CLINICS.keys()+Services.MARKETS.keys()+Services.DOJOS.keys()+Branches.CASES.keys()+["rimwatch_battle_tower","drakeperch_apex_colosseum"]
		if mode=="sample":
			ids = ["amberlink_med_bay","ashcradle_med_bay","fernhollow_med_bay","tideglass_med_bay","frosthearth_med_bay","fusion_abyssal_med_bay","ochrebasin_tech_mart","citadel_approach_med_bay","tideglass_battle_dojo","fernhollow_ginkgo_lab","drakeperch_med_bay","rimwatch_supply_tent","sparkcrag_tech_mart"]
		var catalog := "res://.godot/frames107/doors.json"
		if not FileAccess.file_exists(catalog):
			push_error("Run capture_dioramas first for its door inventory")
			get_tree().quit(1)
			return
		buildings=JSON.parse_string(FileAccess.get_file_as_string(catalog))
		if mode in ["fronts","before"]:
			var places := {}
			for id in ids:
				if buildings.has(id): places[buildings[id][0]]=true
			for file in places:
				var town = load(file).instantiate()
				add_child(town)
				await wait(28)
				for b in town.find_children("*","StaticBody2D",true,false):
					if b is OverworldBuilding and b.building_id in ids:
						var p = town.player
						p.global_position = b.global_position + Vector2(0,32)
						await wait(6)
						town.hd2d_stage._snap_camera_to_player()
						await wait(14)
						var camera:Camera3D = town.hd2d_stage.camera
						var original := camera.transform
						var lens := camera.fov
						town.hd2d_stage.set_process(false)
						camera.position += Vector3(0,1.34,-.75)
						camera.fov += 6.
						await take("Outside",b.building_id,file)
						camera.fov = lens
						camera.transform = original
						town.hd2d_stage.set_process(true)
				await dispose(town)
		else:
			for id in ids:
				if buildings.has(id):
					var item=buildings[id]
					await room("Inside",id,item[1],item[0])
					if mode=="districts" and Services.CLINICS.has(id):
						await room("Upstairs",id,"res://overworld/interiors/medbay_2f.tscn",item[0])
	printout.close()
	print("DONE ",mode," ",visited.size())
	get_tree().quit(int(failed))
