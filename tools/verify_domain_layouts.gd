extends Node

const Atlas = preload("res://scripts/world/domain_atlas.gd")
const Form = preload("res://scripts/world/legendary_landform.gd")
var errors := 0
var forks := 0
var plans := {}
var paths := {}
var summits := {}
var maps := {}

func _ready():
	call_deferred("run")

func fail(msg):
	errors += 1
	printerr(msg)

func unique(key, index, id):
	if index.has(key):
		fail(id+" duplicates "+index[key])
	index[key] = id

func walk(form, side:float):
	var p := Vector3(0,0,form.start_z)
	for end in [-1.28,form.start_z+1.6]:
		while not is_equal_approx(p.z,end):
			var z := move_toward(p.z,end,.035)
			var prev_z := p.z
			p = form.stride(p,z,side*.001,.035)
			z = p.z
			if is_equal_approx(prev_z,z) and not is_equal_approx(z,end):
				fail(form.species+" stalled on turn")
				return
			var bounds:Vector2 = form.banks(z)
			var gap:float = form.opening(z)
			var lane := (p.x-(bounds.x+bounds.y)*.5)*side
			if not p.is_finite() or p.x < bounds.x+.309 or p.x > bounds.y-.309 or (gap>.001 and lane < gap):
				fail("%s left bank at %s" % [form.species,p])
				return

func record(id, key, compact):
	if not Atlas.PLANS.has(id) or not Form.MAPS.has(id):
		fail("Missing survey "+id)
		return
	var form = Form.new(id,Color.WHITE,compact)
	var course:String = Atlas.PLANS[id][0]
	if not compact:
		unique(course,plans,id)
		walk(form,-1.)
		walk(form,1.)
		if form.channels.max() > 0:forks += 1
	unique(str(form.road), paths, key)
	unique(str(form.summit), summits, key)
	for i in range(0,form.markers.length(),2):
		if not form.markers[i] in ["E","W"] or int(form.markers[i+1]) not in range(1,course.length()/2+1):
			fail(id+" bad landmark "+str(form.markers))
	var road := []
	for i in form.road.size():
		var p:Vector3 = form.road[i]
		if form.channels[i]<0 or (p.y-p.x)*.5-form.channels[i]<.81:
			fail(id+" narrow lane "+str(p))
		road.append([p.x,p.y,p.z,form.channels[i]])
	var summit := []
	for p in form.summit:
		summit.append([p.x,p.y,p.z,0])
	maps[key] = [road,summit,form.land,form.crest,form.landmark,form.markers,id]

func run():
	var book = JSON.parse_string(FileAccess.get_file_as_string("res://data/legendary_canon_domains.json"))
	for id in book:
		record(id,"Domain__"+id,false)
	for file in DirAccess.get_files_at("res://overworld/sanctuaries"):
		if file.ends_with(".tscn"):
			var room = load("res://overworld/sanctuaries/"+file).instantiate()
			record(room.legendary_species_id,"Sanctuary__"+file.get_basename(),true)
			room.free()
	if not errors:
		var out = FileAccess.open("res://.godot/atlas108.json",FileAccess.WRITE)
		out.store_string(JSON.stringify(maps))
		out.close()
	print("SURVEYS ",plans.size()," domains, ",forks," forked, ",paths.size()," paths, ",summits.size()," summits, ",errors," failures")
	get_tree().quit(int(errors > 0))
