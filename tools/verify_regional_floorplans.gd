extends Node

# Run the scene in a separate user profile, as each interior requests an autosave.
const Landform = preload("res://scripts/world/legendary_landform.gd")
const Services = preload("res://scripts/hd2d/service_plan.gd")
const Homes = preload("res://scripts/hd2d/residence_plan.gd")
var errors := 0
var doors := 0
var actions := 0


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("check")


func fail(msg):
	errors += 1
	print("FAIL ", msg)


func check():
	GameState.reset_for_new_game(false)
	GameState.set_flag("starter_chosen", true, false)
	GameState.party = [GameState.create_creature("cycylo", 18)]
	for trial in GameState.APEX_TRIALS:
		GameState.cleared_apex_trials.append(trial.trial_id)
	GameState.set_flag("epoch_citadel_unlocked", true, false)
	var shapes = {}
	var paths = {}
	var book = JSON.parse_string(FileAccess.get_file_as_string("res://data/legendary_canon_domains.json"))
	for id in book:
		if not Landform.MAPS.has(id):
			fail(id+" has no terrain")
			continue
		var form = Landform.new(id, Color.WHITE)
		var key = str(form.summit)
		if shapes.has(key):fail(id+" same arena as "+str(shapes[key]))
		shapes[key] = id
		key = str(form.road)
		if paths.has(key):fail(id+" same approach as "+str(paths[key]))
		paths[key] = id
		for i in range(100):
			var edge = form.banks(8.45-i*0.098)
			if edge.y-edge.x<1.4:fail(id+" narrow path")
		if not ResourceLoader.exists(Landform.ART+"prop_"+form.landmark+".png"):fail(id+" missing artwork")
	var charts = {}
	for id in BuildingInterior.RESIDENCE_PROFILES:
		if not Homes.ROOMS.has(id):
			fail(id+" missing residence")
			continue
		var grid = Homes.ROOMS[id].left(13)
		if charts.has(grid):fail(id+" same plan as "+str(charts[grid]))
		charts[grid] = id
		await visit(id, "res://overworld/interiors/residence_workshop_interior.tscn")
	for id in Services.CLINICS:
		await visit(id, "res://overworld/interiors/med_bay_interior.tscn")
	for id in Services.MARKETS:
		await visit(id, "res://overworld/interiors/tech_mart_interior.tscn")
	for id in Services.DOJOS:
		await visit(id, "res://overworld/interiors/battle_dojo_interior.tscn")
	for folder in ["sanctuaries", "chambers"]:
		for file in DirAccess.get_files_at("res://overworld/"+folder):
			if file.ends_with(".tscn"):
				await visit(file.get_basename(), "res://overworld/"+folder+"/"+file, false)
	print("RESULT ", doors, " rooms, ", actions, " interactions, ", paths.size(), " routes, ", shapes.size(), " arenas, ", errors, " failures")
	get_tree().quit(1 if errors else 0)


func visit(id, sc, has_door = true):
	GameState.clear_last_building_exit()
	if has_door:
		GameState.set_last_building_exit("res://scenes/overworld/fernhollow.tscn", Vector2(220, 210), Vector2.DOWN, id, false)
	var s = load(sc).instantiate()
	add_child(s)
	for i in 3:
		await get_tree().process_frame
	await get_tree().physics_frame
	check_room(s, id)
	s.queue_free()
	for i in 3:
		await get_tree().process_frame
	doors += 1

# Flood from the entrance. Test the real detection ray and the facing-cone fallback
# from reachable positions. Check the exact landing point after resting as well.
func check_room(s, id):
	var p = s.player
	var b = s.get_room_rect().grow(-5.5)
	var q = PhysicsShapeQueryParameters2D.new()
	var shape = RectangleShape2D.new()
	shape.size = Vector2(11.95, 9.95)
	q.shape = shape
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	var space = p.get_world_2d().direct_space_state
	var targets = []
	var offsets = {}
	for n in s.find_children("*", "Node2D", true, false):
		if n==p or n is OverworldFollowerDinosaur:continue
		if n.has_method("interact") and n.visible:
			targets.append(n)
		if "stand_up_offset" in n: offsets[n.name] = n.global_position+n.stand_up_offset
		if "wake_pos_offset" in n: offsets[n.name] = n.global_position+n.wake_pos_offset
		if n.name=="MedBay2FStairWarp": offsets["LiftReturn"] = Vector2(-108, -40)
		if n.name=="MedBayHealer":offsets["HealReturn"] = n.global_position+Vector2(0, 26)
	if s is LegendarySanctuaryChamber:
		var pedestal_targets = 0
		for n in targets:
			if n.global_position.distance_to(s.pedestal_node.global_position) < 1:
				pedestal_targets += 1
		if pedestal_targets != 1 or not targets.has(s.static_interactable):
			fail(id+" needs one active encounter target at the pedestal")
	offsets["Door"] = s.entry_spawn.global_position
	var todo = [s.entry_spawn.global_position]
	var visited = {}
	var reached = {}
	var next_idx = 0
	while next_idx<todo.size():
		var at = todo[next_idx]
		next_idx += 1
		if visited.has(at) or not b.has_point(at): continue
		visited[at] = true
		q.transform = Transform2D(0, at)
		if space.intersect_shape(q, 1).size()>0:continue
		for n in targets:
			if reached.has(n) or n.global_position.distance_to(at)>46: continue
			p.global_position = at
			for dir in [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]:
				p.set_facing(dir)
				p._update_interact_ray()
				if p.get_detected_interactable()==n:
					reached[n] = true
					break
		for label in offsets.keys():
			if at.distance_to(offsets[label])<6:
				q.transform = Transform2D(0, offsets[label])
				if space.intersect_shape(q, 1).size()==0: offsets.erase(label)
		for dir in [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]:
			todo.append(at+dir*3)
	for n in targets:
		if not reached.has(n):fail(str(id, " cannot reach ", n.name, " ", n.global_position))
	for key in offsets:
		fail(str(id, " blocked ", key, " ", offsets[key]))
	actions += reached.size()
	p.global_position = s.entry_spawn.global_position
