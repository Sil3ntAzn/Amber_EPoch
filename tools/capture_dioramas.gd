extends Node
const Stage = preload("res://scripts/expedition/landscape.gd")
## GPU-only location review. Run with isolated APPDATA. Use -- preview for a quick sample.
var output_dir = "res://.godot/frames107/"
var buildings={}
var visited={}
var printout:FileAccess
var failed := false
func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	call_deferred("capture")

func wait(n):
	for f in n: await get_tree().process_frame

func take(cat,id,sc):
	var path=cat+"__"+str(id).replace("/","_")
	if visited.has(path): return
	visited[path]=true
	if HUDToastManager!=null: HUDToastManager.dismiss_all()
	await wait(3)
	await RenderingServer.frame_post_draw
	var im=get_viewport().get_texture().get_image()
	if im==null or im.is_empty():failed=true;print("EMPTY ",path);return
	var er=im.save_png(output_dir+"screens/"+path+".png")
	if er!=OK: failed=true;print("ERR ",path,er);return
	im.resize(288,180,Image.INTERPOLATE_LANCZOS)
	im.save_png(output_dir+"small/"+path+".png")
	printout.store_line(JSON.stringify([cat,id,sc]))
	printout.flush()
	print("SHOT ",visited.size()," ",path)

func dispose(s):
	s.queue_free()
	await wait(3)
	get_tree().paused=false

func room(cat,id,sc,home="",trial=""):
	if not FileAccess.file_exists(sc):failed=true;print("NO ROOM ",id," ",sc);return
	GameState.clear_last_building_exit()
	if home!="":GameState.set_last_building_exit(home,Vector2(220,210),Vector2.DOWN,id,false)
	GameState.current_gym_trial_id=trial
	GameState.active_trial_id=trial
	var s=load(sc).instantiate()
	if trial!="" and "trial_id" in s:s.trial_id=trial
	add_child(s)
	if sc.begins_with("res://scenes/interiors/") and s is Node3D and not get_viewport().get_camera_3d():
		cat="Archive"
		var lens=Camera3D.new()
		s.add_child(lens)
		lens.position=Vector3(0,13,13)
		lens.look_at(Vector3.ZERO)
		lens.fov=44
		lens.make_current()
		var sun=DirectionalLight3D.new()
		s.add_child(sun)
		sun.rotation_degrees=Vector3(-56,-30,0)
	await wait(16)
	await take(cat,id,sc)

	await dispose(s)

func expeditions(preview):
	for id in (["meter","crumb","lock","elder","works"] if preview else Stage.Atlas.SITES.keys()):
		var site=Stage.new()
		add_child(site)
		site.build(id)
		site.focus=site.stops[1]
		site.following=site.focus+Vector2(-1.1,1.32)
		for f in 12:
			site.update_view(1./60.,site.stops[1]+Vector2.DOWN,Vector2.UP,false,0)
			await get_tree().process_frame
		await take("Field",id,site.biome)
		if id in Stage.Atlas.SPANS:
			var mid=site.stops[3]
			site.focus=mid
			site.following=mid+Vector2(-.45,.45)
			for i in 12:
				site.update_view(1./60.,mid,Vector2.UP,false,0)
				await get_tree().process_frame
			await take("Spans",id,site.biome)
		if id in ["meter","crumb","swing","lock","elder","archway","foghorn","postbag"]:
			for k in 3:
				for f in 18:
					site.update_view(1./60.,site.stops[3] if id in Stage.Atlas.SPANS else site.stops[1]+Vector2.DOWN,Vector2.UP,false,0)
					await get_tree().process_frame
				await take("Motion",id+str(k),site.biome)
		await dispose(site)

func capture():
	var preview="preview" in OS.get_cmdline_user_args()
	var domains="domains" in OS.get_cmdline_user_args()
	if "towns" in OS.get_cmdline_user_args():output_dir="res://.godot/towns107/"
	if "rooms" in OS.get_cmdline_user_args():output_dir="res://.godot/rooms107/"
	if domains:output_dir="res://.godot/domains107/"
	if preview:output_dir="res://.godot/quick107/"

	DirAccess.make_dir_recursive_absolute(output_dir+"screens")
	DirAccess.make_dir_recursive_absolute(output_dir+"small")
	printout=FileAccess.open(output_dir+"rooms.jsonl",FileAccess.WRITE)
	GameState.reset_for_new_game(false)
	GameState.set_flag("starter_chosen",true,false)
	GameState.add_caught_creature(GameState.create_creature("kindlony",28),false)
	GameState.trainer_name="Wren"
	for t in GameState.APEX_TRIALS:GameState.cleared_apex_trials.append(t.trial_id)
	GameState.set_flag("epoch_citadel_unlocked",true,false)
	TimeOfDayManager.is_paused=true
	TimeOfDayManager.set_world_time(11.5,true)
	WeatherManager.set_weather("clear",true)
	if domains:
		for species in CanonDomainAssembler.load_all_domain_blueprints():
			GameState.pending_legendary_id=species
			await room("Domain",species,"res://scenes/overworld/CanonLegendaryDomain.tscn")
		printout.close()
		print("DONE DOMAINS ",visited.size())
		get_tree().quit(int(failed))
		return
	if "towns" not in OS.get_cmdline_user_args() and "rooms" not in OS.get_cmdline_user_args():await expeditions(preview)
	if preview:
		for id in ["route_1","basalt_haven","sparkcrag_city","bogstilt","fernhollow"]:
			await room("Regions",id,"res://scenes/overworld/"+id+".tscn")
		await room("Buildings","lab","res://overworld/valencius_lab_interior.tscn")
		await room("Buildings","home","res://overworld/interiors/residence_workshop_interior.tscn")
		get_tree().quit(int(failed))
		return
	var rooms_only="rooms" in OS.get_cmdline_user_args()
	if rooms_only:
		var inventory := "res://.godot/frames107/doors.json"
		if not FileAccess.file_exists(inventory):
			push_error("Run the full scene scan first to catalogue doors")
			get_tree().quit(1)
			return
		buildings = JSON.parse_string(FileAccess.get_file_as_string(inventory))
	for file in DirAccess.get_files_at("res://scenes/overworld"):
		if rooms_only:break
		if not file.ends_with(".tscn") or file=="CanonLegendaryDomain.tscn":continue
		var sc="res://scenes/overworld/"+file
		var s=load(sc).instantiate()
		add_child(s)
		await wait(24)
		var id=file.get_basename()
		await take("Regions",id,sc)
		if s is OverworldZone2D:
			for b in s.find_children("*","StaticBody2D",true,false):
				if b is OverworldBuilding and b.interior_scene_path!="":
					var bid=str(b.building_id)
					if bid=="":bid=str(b.name)
					buildings[bid]=[sc,b.interior_scene_path]
			if id in ["whaleback_viaduct","tideglass_cove","bogstilt","sparkcrag_city","epoch_citadel_approach"]:
				s.player.global_position={"whaleback_viaduct":Vector2(510,175),"tideglass_cove":Vector2(712,102),"bogstilt":Vector2(209,279),"sparkcrag_city":Vector2(510,210),"epoch_citadel_approach":Vector2(380,218)}[id]
				await wait(36)
				await take("Regions",id+"__detail",sc)
			if s.zone_id in ["rimwatch_camp","drakeperch","epoch_citadel","kpg_central_spire","prism_shoreline"]:
				TimeOfDayManager.set_world_time(0.5,true)
				await wait(77)
				await take("Regions",id+"__night",sc)
				TimeOfDayManager.set_world_time(11.5,true)
				await wait(77)
			if id in ["cycad_spire","ashcradle","tideglass_cove"]:
				s.player.global_position={"cycad_spire":Vector2(332,169),"ashcradle":Vector2(288,476),"tideglass_cove":Vector2(108,155)}[id]
				await wait(52)
				await take("Regions",id+"__"+{"cycad_spire":"gate","ashcradle":"pit","tideglass_cove":"cottage"}[id],sc)

		await dispose(s)
	if "towns" in OS.get_cmdline_user_args():
		printout.close()
		print("DONE TOWNS ",visited.size())
		get_tree().quit(int(failed))
		return
	var archive=FileAccess.open(output_dir+"doors.json",FileAccess.WRITE)
	archive.store_string(JSON.stringify(buildings))
	archive.close()
	for t in GameState.APEX_TRIALS:
		var sc="res://overworld/interiors/"+("apex_trial_1" if t.trial_id=="trial_01_taro" else "trial_arena_interior")+".tscn"
		await room("Gyms",t.trial_id,sc,"",t.trial_id)
	for id in GameState.HIDDEN_GROTTO_TABLES:
		GameState.active_grotto_id=id
		await room("Grottos",id,"res://overworld/hidden_grotto_interior.tscn")
	var handled={}
	for id in buildings:
		var sc=buildings[id][1]
		if "trial_" in sc or "arena_battle" in sc:continue
		if "/interiors/" in sc and ("residence_" in sc or "tech_mart" in sc or "med_bay" in sc or "battle_dojo" in sc):
			await room("Homes" if "residence_" in sc else "Shops",id,sc,buildings[id][0])
			handled[sc]=true
		else:
			# Some doors load the same base scene with a different gallery or tower.
			await room("Buildings",id,sc,buildings[id][0])
			handled[sc]=true
	for id in BuildingInterior.RESIDENCE_PROFILES:
		if not buildings.has(id):
			await room("Homes",id,"res://overworld/interiors/residence_workshop_interior.tscn","res://scenes/overworld/fernhollow.tscn")
	for folder in ["overworld/interiors","scenes/interiors","scenes/interior","overworld/chambers","scenes/pois","scenes/landmarks","overworld/sanctuaries"]:
		for file in DirAccess.get_files_at("res://"+folder):
			if not file.ends_with(".tscn") or file in ["TrophyPlaqueProp.tscn","trial_arena_interior.tscn","apex_trial_1.tscn"]: continue
			var sc="res://"+folder+"/"+file
			if sc not in handled:await room("Local" if folder=="overworld/interiors" else folder.get_file().capitalize(),file.get_basename(),sc)
	for id in ["amber_arcade_interior","amber_preserve_dome","amber_preserve_lobby","apex_observatory","epoch_citadel_hub","epoch_council_chamber","fossil_nursery_interior","valencius_lab_interior"]:
		var sc="res://overworld/"+id+".tscn"
		if sc not in handled:await room("Buildings",id,sc)
	await room("Archive","fernhollow_camp","res://scenes/fernhollow_camp.tscn")
	printout.close()
	print("DONE LAYOUTS ",visited.size())
	get_tree().quit(int(failed))
