extends Node

# Run the scene in a separate user profile, as each interior requests an autosave.
const Landform = preload("res://scripts/world/legendary_landform.gd")
const Services = preload("res://scripts/hd2d/service_plan.gd")
const Homes = preload("res://scripts/hd2d/residence_plan.gd")
var errors := 0
var doors := 0
var actions := 0
var exhibit_titles := {}


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("check")


func fail(msg):
	errors += 1
	print("FAIL ", msg)


# A see-through walkway can still have correct movement bounds. Test the actual
# emitted deck triangles with Godot's clockwise front face convention.
func check_deck(form: Landform, samples: Array[Vector3], is_road: bool) -> void:
	var root := Node3D.new()
	var material := StandardMaterial3D.new()
	form._span(root, samples, is_road, [material, material, material])
	var piece := root.get_child(0) as MeshInstance3D
	var vertices: PackedVector3Array = piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if vertices.is_empty():
		fail(form.species + " missing " + piece.name)
	for i in range(0, vertices.size(), 3):
		var first := vertices[i + 1] - vertices[i]
		var second := vertices[i + 2] - vertices[i]
		if first.cross(second).y >= 0.0:
			fail(form.species + " inverted or collapsed " + piece.name)
			break
	root.free()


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
		check_deck(form, form.road, true)
		check_deck(form, form.summit, false)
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
		await visit(id, "res://overworld/interiors/medbay_2f.tscn", true, false)
	for id in Services.MARKETS:
		await visit(id, "res://overworld/interiors/tech_mart_interior.tscn")
	for id in Services.DOJOS:
		await visit(id, "res://overworld/interiors/battle_dojo_interior.tscn")
	await visit("fusion_splice_lab", "res://overworld/interiors/paleo_lab_interior.tscn", true, false)
	for id in ["basalt_valencius_lab", "fernhollow_ginkgo_lab", "cycad_fuse_crucible_lab"]:
		await visit(id,"res://overworld/valencius_lab_interior.tscn",true,false)
	for id in ["epoch_citadel_grand_hub","worldhearth_geyserwind_hall"]:
		await visit(id,"res://overworld/epoch_citadel_hub.tscn",true,false)
	for id in ["rimwatch_battle_tower", "drakeperch_apex_colosseum"]:
		await visit(id,"res://scenes/interiors/ApexBattleColosseum.tscn",true,false)
	for folder in ["sanctuaries", "chambers"]:
		for file in DirAccess.get_files_at("res://overworld/"+folder):
			if file.ends_with(".tscn"):
				await visit(file.get_basename(), "res://overworld/"+folder+"/"+file, false)
	print("RESULT ", doors, " rooms, ", actions, " interactions, ", paths.size(), " routes, ", shapes.size(), " arenas, ", errors, " failures")
	get_tree().quit(1 if errors else 0)


var galleries := {}
func visit(id, sc, has_door = true, needs_gallery = true):
	GameState.clear_last_building_exit()
	var outside = ValenciusLabInterior.BRANCH_EXITS.get(id, "res://scenes/overworld/fernhollow.tscn")
	if id == "fusion_splice_lab":
		outside = "res://scenes/overworld/fusion_splice_port.tscn"
	if has_door:
		GameState.set_last_building_exit(outside, Vector2(220, 210), Vector2.DOWN, id, false)
	var s = load(sc).instantiate()
	add_child(s)
	for i in 3:
		await get_tree().process_frame
	await get_tree().physics_frame
	if has_door and needs_gallery:
		if not s.gallery:
			fail(id+" lacks a gallery")
		else:
			var boundary = str(s.gallery.edge)
			if galleries.has(boundary):fail(id+" same shell as "+galleries[boundary])
			galleries[boundary] = id
			var note = s.find_child("WindowExhibit",true,false)
			if note == null or note.resolve_next_line()!=s.gallery.lot[5]:fail(id+" missing exhibit text")
			var title = str(s.gallery.lot[6]).to_upper()
			if title.is_empty() or exhibit_titles.has(title) or note == null or note.speaker_title != title:
				fail(id+" invalid or duplicate window title "+title)
			exhibit_titles[title] = id
			if not ResourceLoader.exists("res://assets/sprites/furniture_hd2d/"+s.gallery.lot[4]+".png"):fail(id+" missing exhibit art")
	if Services.CLINICS.has(id) or Services.DOJOS.has(id) or Services.MARKETS.has(id):
		if not s.find_child("Trade_"+id,true,false):fail(id+" absent workshop in "+sc)
	if not needs_gallery:
		var expected = preload("res://scripts/hd2d/branch_exhibits.gd").CASES.get(id,[]).size()
		if s.find_children("BranchExhibit*", "Node2D", true, false).size() != expected:
			fail(id+" incorrect exhibit count")
	check_room(s, id)
	if id == "fusion_splice_lab":
		for station in ["SpliceResearcher", "AmberBoxTerminal", "RevivalMatrixTerminal"]:
			if not s.find_child(station,true,false):fail("missing terminal or researcher " + station)
		if s.find_child("StarterPod*",true,false):fail("starter pods at Splice Port")
	if s is ValenciusLabInterior or id == "fusion_splice_lab":
		var destination = {}
		s.exit_triggered.connect(func(data): destination.merge(data), CONNECT_ONE_SHOT)
		s.trigger_exit(s.player,false)
		if destination.get("scene_path")!=outside or destination.get("building_id")!=id or destination.get("exit_pos")!=Vector2(220,210):
			fail("incorrect lab exit "+id)
		if s is ValenciusLabInterior and s.hd2d_stage._residence_id!=id:fail("incorrect gallery "+id)
	s.queue_free()
	for i in 3:
		await get_tree().process_frame
	doors += 1

# Flood from the entrance. Test the real detection ray and the facing-cone fallback
# from reachable positions. Check the exact landing point after resting as well.
func check_room(s, id):
	var p = s.player
	var entry = s.entry_spawn.global_position if s is BuildingInterior else p.global_position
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
	offsets["Door"] = entry
	var todo = [entry]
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
	p.global_position = entry
