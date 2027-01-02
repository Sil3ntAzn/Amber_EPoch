extends Node
## Run with isolated APPDATA under .godot. The capture loads interiors that autosave.
## After -- pass an output folder name, then optionally sample, outdoors or domains.
const SIGHTS := {
	"bellwick": Vector2(439, 230),
	"basalt_haven": Vector2(555, 164),
	"ochrebasin": Vector2(308, 281),
	"fernhollow": Vector2(412, 240),
	"whaleback_viaduct": Vector2(510, 175),
	"tideglass_cove": Vector2(712, 102),
	"bogstilt": Vector2(209, 279),
	"sparkcrag_city": Vector2(510, 210),
	"epoch_citadel_approach": Vector2(380, 218),
}
const SAMPLE := [
	"bellwick", "basalt_haven", "tideglass_cove", "whaleback_viaduct",
	"sparkcrag_city", "bogstilt", "fusion_coral_atoll", "frosthearth",
]

var args := OS.get_cmdline_user_args()
var output := ProjectSettings.globalize_path("res://.godot/") + (args[0].validate_filename() if args.size() else "world") + "/"
var errors := 0
var buildings = {}
var visited = {}
var printout: FileAccess


func _ready():
	var isolated := ProjectSettings.globalize_path("res://.godot/").replace("\\", "/").to_lower()
	if not OS.get_user_data_dir().replace("\\", "/").to_lower().begins_with(isolated):
		push_error("Use a disposable game profile under the project's .godot folder.")
		get_tree().quit(1)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("capture")


func wait(n):
	for f in n: await get_tree().process_frame


func take(cat, id, sc):
	var path = cat + "__" + str(id).replace("/","_")
	if visited.has(path): return
	visited[path] = true
	if HUDToastManager != null: HUDToastManager.dismiss_all()
	await wait(3)
	await RenderingServer.frame_post_draw
	var im = get_viewport().get_texture().get_image()
	if im == null or im.is_empty() or im.save_png(output + "screens/" + path + ".png") != OK:
		errors += 1
		push_error("Failed to save " + path)
		return
	im.resize(288, 180, Image.INTERPOLATE_LANCZOS)
	if im.save_png(output + "small/" + path + ".png") != OK:
		errors += 1
		push_error("Thumbnail failed for " + path)
	printout.store_line(JSON.stringify([cat, id, sc]))
	printout.flush()
	print("SHOT ", visited.size()," ", path)


func dispose(s):
	s.queue_free()
	await wait(3)
	get_tree().paused = false


# Keep the actor still and frame the building instead of triggering story volumes.
func frontage(zone, house, bid, sc):
	var cam = zone.get_viewport().get_camera_3d()
	if not is_instance_valid(cam):
		errors += 1
		push_error("No camera at "+bid)
		return
	var stage = cam.get_parent()
	var previous = cam.global_transform
	var optics = cam.attributes
	var active = stage.is_processing()
	var physics = stage.is_physics_processing()
	stage.set_process(false)
	stage.set_physics_process(false)
	var layers = []
	for layer in get_tree().root.find_children("*","CanvasLayer",true,false):
		if layer.visible:
			layer.visible = false
			layers.append(layer)
	var at = house.global_position / 16.0
	var height = 4.8 if ("tower" in bid or "syndicate_hq" in bid or "arcade" in bid) else 2.1
	if bid=="sparkcrag_wind_wheel_generator":height=2.88
	var focus = Vector3(at.x,height,at.y-0.85)
	cam.attributes = CameraAttributesPractical.new()
	cam.global_position = focus + Vector3(2.45,6.1,10.1) * (1.57 if height>3 else 1.0)
	cam.look_at(focus,Vector3.UP)
	# Use the same sightline test as play, with the camera at this door.
	var shown={}
	if stage.has_method("update_street_cutaway"):
		for building in stage._foreground_towers:shown[building]=building.visible
		stage.update_street_cutaway(house.global_position,cam.global_position)
	await take("Facades",bid,sc)
	for building in shown:building.visible=shown[building]
	for layer in layers:
		if is_instance_valid(layer):layer.visible = true
	cam.attributes = optics
	cam.global_transform = previous
	stage.set_process(active)
	stage.set_physics_process(physics)


func overview(s, cat, id, sc):
	var c = s.get_viewport().get_camera_3d()
	if not is_instance_valid(c): return
	for layer in s.find_children("*","CanvasLayer", true, false):
		layer.visible = false
	var env = c.get_world_3d().environment
	if env:
		c.environment = env.duplicate()
		c.environment.fog_enabled = false
		c.environment.volumetric_fog_enabled = false
	var stage = c.get_parent()
	stage.set_process(false)
	stage.set_physics_process(false)
	var target = Vector3.ZERO
	var zoom = 16.3
	var angle = 0.68
	if s is OverworldZone2D:
		target = Vector3(s.map_tiles_w/2.0, 0.5, s.map_tiles_h/2.0)
		angle = 0.44
		zoom = max(s.map_tiles_h * 0.96, s.map_tiles_w * 0.67)
	elif cat == "Gyms": zoom = 17.8
	elif cat == "Homes": zoom = 8.3
	elif cat == "Shops": zoom = 10.1
	elif cat == "Sanctuaries": zoom = 17.3
	if s is BuildingInterior and s.gallery:
		target.x = s.gallery.lot[0]/64.0
		zoom = max(zoom, s.get_room_rect().size.x/49.0 + 0.85)
	c.attributes = CameraAttributesPractical.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = zoom
	c.far = 330
	c.global_position = target + Vector3(0, 38.0, 38.0 * angle)
	c.look_at(target, Vector3.UP)
	await take(cat, id, sc)


func room(cat, id, sc, home = "", trial = ""):
	if not FileAccess.file_exists(sc):
		push_error("Missing room " + sc)
		errors += 1
		return
	GameState.clear_last_building_exit()
	if home != "":
		GameState.set_last_building_exit(home, Vector2(220, 210), Vector2.DOWN, id, false)
	GameState.current_gym_trial_id = trial
	GameState.active_trial_id = trial
	var s = load(sc).instantiate()
	if trial != "" and "trial_id" in s:
		s.trial_id = trial
	add_child(s)
	if sc.begins_with("res://scenes/interiors/") and s is Node3D and not get_viewport().get_camera_3d():
		print("Unwired scene without a game camera ", sc)
		await dispose(s)
		return
	await wait(28)
	await take(cat, id, sc)
	if args.has("galleries") and id in ["basalt_cottage_east","bellwick_loft","amberlink_med_bay","ashcradle_herb_apothecary"]:
		TimeOfDayManager.set_world_time(22.5,true)
		await wait(48)
		await take("Night",id,sc)
		TimeOfDayManager.set_world_time(11.5,true)
		await wait(48)
	if cat in ["Gyms","Homes","Shops","Sanctuaries","Chambers"]:
		await overview(s, cat, id + "__plan", sc)
	await dispose(s)


func capture():
	DirAccess.make_dir_recursive_absolute(output + "screens")
	DirAccess.make_dir_recursive_absolute(output + "small")
	printout = FileAccess.open(output + "rooms.jsonl", FileAccess.WRITE)
	GameState.reset_for_new_game(false)
	GameState.set_flag("starter_chosen", true, false)
	GameState.party = [GameState.create_creature("cycylo", 18)]
	GameState.trainer_name = "Wren"
	for t in GameState.APEX_TRIALS:
		GameState.cleared_apex_trials.append(t.trial_id)
	GameState.set_flag("epoch_citadel_unlocked", true, false)
	TimeOfDayManager.is_paused = true
	TimeOfDayManager.set_world_time(11.5, true)
	WeatherManager.set_weather("clear", true)
	if args.has("galleries"):
		var fd=FileAccess.open("res://.godot/"+args[2].validate_filename()+"/doors.json",FileAccess.READ)
		var doors=JSON.parse_string(fd.get_as_text())
		for bid in preload("res://scripts/hd2d/window_gallery.gd").LOTS:
			var row=doors.get(bid,["res://scenes/overworld/fernhollow.tscn","res://overworld/interiors/residence_workshop_interior.tscn"])
			await room("Homes" if "residence_" in row[1] else "Shops",bid,row[1],row[0])
		printout.close()
		print("DONE GALLERIES ", visited.size())
		get_tree().quit(1 if errors else 0)
		return
	if args.has("branches"):
		for bid in ValenciusLabInterior.BRANCH_EXITS:
			await room("Buildings", bid,"res://overworld/valencius_lab_interior.tscn",ValenciusLabInterior.BRANCH_EXITS[bid])
		printout.close()
		print("DONE LABS ",visited.size())
		get_tree().quit(1 if errors else 0)
		return
	if args.has("domains"):
		var path = "res://scenes/overworld/CanonLegendaryDomain.tscn"
		for species in CanonDomainAssembler.load_all_domain_blueprints(true):
			GameState.pending_legendary_id = species
			var domain = load(path).instantiate()
			add_child(domain)
			await wait(10)
			if domain.active_species_id != species:
				errors += 1
				push_error("Domain mismatch for " + species)
			await take("Domains", species, path)
			await dispose(domain)
		printout.close()
		print("DONE DOMAINS ", visited.size())
		get_tree().quit(1 if errors else 0)
		return
	for file in DirAccess.get_files_at("res://scenes/overworld"):
		if not file.ends_with(".tscn") or file == "CanonLegendaryDomain.tscn":
			continue
		if args.has("sparkcrag") and file.get_basename()!="sparkcrag_city":
			continue
		if args.has("sample") and file.get_basename() not in SAMPLE:
			continue
		var sc = "res://scenes/overworld/" + file
		var s = load(sc).instantiate()
		add_child(s)
		await wait(24)
		var id = file.get_basename()
		await take("Regions", id, sc)
		if s is OverworldZone2D:
			for b in s.find_children("*","StaticBody2D", true, false):
				if b is OverworldBuilding and b.interior_scene_path != "":
					var bid = str(b.building_id)
					if bid == "":
						bid = str(b.name)
					buildings[bid] = [sc, b.interior_scene_path]
					if args.has("facades"):
						await frontage(s,b,bid,sc)
			if SIGHTS.has(id):
				s.player.global_position = SIGHTS[id]
				await wait(36)
				await take("Regions", id + "__detail", sc)
			if s.zone_id in ["rimwatch_camp","drakeperch","epoch_citadel","kpg_central_spire","prism_shoreline"]:
				TimeOfDayManager.set_world_time(0.5, true)
				await wait(77)
				await take("Regions", id + "__night", sc)
				TimeOfDayManager.set_world_time(11.5, true)
				await wait(77)
			if id in ["cycad_spire","ashcradle","tideglass_cove"]:
				s.player.global_position = {"cycad_spire":Vector2(332, 169),"ashcradle":Vector2(288, 476),"tideglass_cove":Vector2(108, 155)}[id]
				await wait(52)
				await take("Regions", id + "__" + {"cycad_spire":"gate","ashcradle":"pit","tideglass_cove":"cottage"}[id], sc)
			await overview(s,"Atlas", id, sc)
		await dispose(s)
	var archive = FileAccess.open(output + "doors.json", FileAccess.WRITE)
	archive.store_string(JSON.stringify(buildings))
	archive.close()
	if args.has("outdoors"):
		printout.close()
		print("DONE OUTDOORS ", visited.size())
		get_tree().quit(1 if errors else 0)
		return
	if args.has("sample"):
		for bid in ["bellwick_archive","basalt_cottage_green","bellwick_loft","basalt_cottage_cove"]:
			await room("Homes", bid,"res://overworld/interiors/residence_workshop_interior.tscn","res://scenes/overworld/basalt_haven.tscn")
		await room("Buildings","lab","res://overworld/valencius_lab_interior.tscn")
		await room("Gyms","trial_01_taro","res://overworld/interiors/apex_trial_1.tscn","","trial_01_taro")
		print("DONE SAMPLE")
		get_tree().quit(1 if errors else 0)
		return
	for t in GameState.APEX_TRIALS:
		var sc = "res://overworld/interiors/" + ("apex_trial_1" if t.trial_id == "trial_01_taro" else "trial_arena_interior") + ".tscn"
		await room("Gyms", t.trial_id, sc,"", t.trial_id)
	for id in GameState.HIDDEN_GROTTO_TABLES:
		GameState.active_grotto_id = id
		await room("Grottos", id,"res://overworld/hidden_grotto_interior.tscn")
	var handled = {}
	for id in buildings:
		var sc = buildings[id][1]
		if "trial_" in sc or "arena_battle" in sc:
			continue
		if "/interiors/" in sc and ("residence_" in sc or "tech_mart" in sc or "med_bay" in sc or "battle_dojo" in sc):
			await room("Homes" if "residence_" in sc else "Shops", id, sc, buildings[id][0])
			handled[sc] = true
		elif sc not in handled or id in ["fernhollow_ginkgo_lab", "cycad_fuse_crucible_lab", "basalt_valencius_lab", "worldhearth_geyserwind_hall", "epoch_citadel_grand_hub", "rimwatch_battle_tower","drakeperch_apex_colosseum"]:
			await room("Buildings", id, sc, buildings[id][0])
			handled[sc] = true
	for id in BuildingInterior.RESIDENCE_PROFILES:
		if not buildings.has(id):
			await room("Homes", id,"res://overworld/interiors/residence_workshop_interior.tscn","res://scenes/overworld/fernhollow.tscn")
	for folder in ["overworld/interiors","scenes/interiors","scenes/interior","overworld/chambers","scenes/pois","scenes/landmarks","overworld/sanctuaries"]:
		for file in DirAccess.get_files_at("res://" + folder):
			if not file.ends_with(".tscn") or file in ["TrophyPlaqueProp.tscn","trial_arena_interior.tscn","apex_trial_1.tscn"]: continue
			var sc = "res://" + folder + "/" + file
			if sc not in handled:
				await room("Local" if folder == "overworld/interiors" else folder.get_file().capitalize(), file.get_basename(), sc)
	for id in ["amber_arcade_interior","amber_preserve_dome","amber_preserve_lobby","apex_observatory","epoch_citadel_hub","epoch_council_chamber","fossil_nursery_interior","valencius_lab_interior"]:
		var sc = "res://overworld/" + id + ".tscn"
		if sc not in handled:
			await room("Buildings", id, sc)
	printout.close()
	print("DONE LAYOUTS ", visited.size())
	get_tree().quit(1 if errors else 0)
