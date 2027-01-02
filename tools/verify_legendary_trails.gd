extends Node

const Trail = preload("res://scripts/world/legendary_trail.gd")
const Venue := preload("res://scripts/hd2d/battle_venue.gd")
const Kit = preload("res://ui/field_kit.gd")
var failures := 0
var checks := 0


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("[FAIL] ", description)


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	call_deferred("_run")


# Simulate the end of each step, including automatic movement over thin ice.
func reachable(path: Control) -> Dictionary:
	var seen := {path.start:true}
	var queue := [path.start]
	while not queue.is_empty():
		var pos: Vector2i = queue.pop_front()
		for dir in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
			var end: Vector2i = pos + dir
			if not path.cells.has(end): continue
			var side := Vector2i(dir.y,dir.x)
			while path.kind == "ice" and path.cells.has(end+dir) and not path.cells.has(end+side) and not path.cells.has(end-side):
				end += dir
			if not seen.has(end):
				seen[end] = true
				queue.append(end)
	return seen


func _run() -> void:
	GameState.reset_for_new_game(false)
	GameState.party = [GameState.create_creature("kindlony", 10)]
	var records: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/legendary_canon_domains.json"))
	var rooms := 0
	for site in Kit.Surveys.SITES.values():
		check(GameState.HABITAT_ENCOUNTERS.has(site[3]), str(site[2]) + " valid battle biome")
	for file in DirAccess.get_files_at("res://overworld/sanctuaries/"):
		if not file.ends_with(".tscn"): continue
		var scene := "res://overworld/sanctuaries/" + file
		var chamber: Node = load(scene).instantiate()
		var id := Trail.species_at(scene)
		check(id == chamber.legendary_species_id and not Trail.blueprint(id).is_empty(), file)
		rooms += 1
		chamber.free()
	# Lapras and Quetzalquaza have physical chambers outside the domain list.
	var domain_ids := records.keys()
	records.merge(Trail.EXTRA)
	var path := Trail.new()
	var routes := {"articuno":"LURD","zapdos":"DDUURRRDDRDD","moltres":"DDRDDRRRUUUU","rayquaza":"LLLDDDRRUUL","giratina":"DDDDUULLRRUUDDDD","glaciopleur":"UURRRRDDLDDLLL"}
	var directions := {"L":Vector2i.LEFT,"R":Vector2i.RIGHT,"U":Vector2i.UP,"D":Vector2i.DOWN}
	for id in Trail.EXTRAS:
		path.configure(id)
		var initial := int(GameState.bag.get("ultra_ball",0))
		path.begin_trace()
		path.leave_trace()
		check(not path.tracing and not GameState.has_flag("trail_cache_"+id),id+" skip")
		for attempt in 2:
			path.begin_trace()
			for letter in routes[id]:
				path.walk_trace(directions[letter])
			check(not path.tracing and path.taps.size()==3,id+" cache puzzle")
		check(int(GameState.bag.get("ultra_ball",0))==initial+2,id+" one-time reward")
	for id in records:
		var data: Dictionary = records[id]
		check(Trail.PATHS.has(data.trail) and (Trail.EXTRA.has(id) or Kit.STOPS.has(data.departure)),id)
		path.configure(id)
		var stage := Venue.choose({"domain_trail": data.trail, "canon_domain_species": id}, "obsidian_ossuary")
		check(stage.size() == 3 and stage[0] == "domain_" + id and Venue.has_own_floor(stage[0]), id + " carries its trail into battle")
		check(not FieldEffectManager.get_field_meta(Venue.domain_field(data.trail)).is_empty(),id + " playable field")
		var seen := reachable(path)
		check(seen.has(path.goal) and path.marks.size() == 2 and path.marks[0] != path.marks[1], id + " destination")
		check(not path.survey(), id + " start")
		for point in path.marks:
			path.tile = point
			check(seen.has(point) and path.survey() and path.trail_lights.has(point), id + " clue")
	path.free()
	for id in ["shadow_lugia", "shadow_ho_oh", "primal_dialga"]:
		var ctx := ChronoRiftManager.build_rift_battle_context(id, "corrupted_rift")
		var stage := Venue.choose(ctx, "tideglass_cove")
		check(not ctx.enter_canon_domain and stage.size() == 3 and stage[0] == "domain_" + id, id + " direct battle venue")
		check(ctx.get("overworld_weather") == "clear" and ctx.get("field_effect_id") == Venue.domain_field(records[id].trail),
				id + " local field replaces departure weather")
	var ultra := Venue.choose({"domain_trail":"lab", "is_ultra_necrozma_boss":true, "canon_domain_species":"necrozma"}, "obsidian_ossuary")
	check(ultra[0] == "ultra_megalo" and ultra[2] == "NIGHT_ECLIPSE", "Pre-capture Megalo sky")
	var tower := Venue.choose({"return_scene_path":"res://scenes/interiors/ObsidianSyndicateHQ.tscn"}, "sparkcrag_city")
	check(tower[0] == "society_hq", "Indoor executive floor overrides city weather deck")
	var kit := Kit.new()
	kit.origin = "sparkcrag"
	kit.show_page("habitats")
	check(kit.rows.size()==Kit.STOPS.size() and kit.rows[kit.index][0]=="sparkcrag", "local routes")
	var total := 0
	for town in kit.departures:
		for row in kit.departures[town]:
			total += 1
			kit.trailhead = town
			check(not kit._departure_rule(row).is_empty(), row[0]+" locked")
			check(row[4].departure == town, row[0]+" departure")
	kit.trailhead = "sparkcrag"
	kit.show_page("sightings")
	GameState.set_flag("champion_defeated", true, false)
	for row in kit.rows:
		if row[0] == "zapdos":
			check(kit._departure_rule(row) == "", "power plant open")
			kit.origin = "bogstilt"
			check(not kit._departure_rule(row).is_empty(), "wrong town")
			kit.origin = "sparkcrag"
			GameState.chrono_rift_caught["zapdos"] = true
			check(not kit._departure_rule(row).is_empty(), "duplicate denied")
	kit.show_page("habitats")
	var indexed := {}
	for town in kit.departures:
		kit.origin = town
		kit.trailhead = town
		for row in kit.departures[town]:
			var id := str(row[0])
			check(not indexed.has(id) and row[4].departure == town, id + " unique departure")
			indexed[id] = true
			if row[2] == "field_survey":
				if row[3].group == "Synapse" or id == "quetzalquaza":
					check(not kit._departure_rule(row).is_empty(), id + " story gate")
				else:
					check(kit._departure_rule(row).is_empty(), id + " survey at home")
				if row[3].fixed:
					var seen_before := GameState.is_species_seen(id)
					var survey := Kit.Surveys.battle(row[3])
					check(survey.enter_canon_domain and survey.enemy_species_id == id, id + " leads to domain")
					check(GameState.is_species_seen(id) == seen_before, id + " no premature sighting")
				kit.origin = "elsewhere"
				check(not kit._departure_rule(row).is_empty(), id + " survey away")
				kit.origin = town
			elif row[2] == "corrupted_rift":
				var ctx := kit._trail_context(row)
				check(ctx.enter_canon_domain and ctx.is_corrupted_rift, id + " walking approach")
	for id in domain_ids:
		check(indexed.has(id), id + " in postgame trail index")
	for entry in GameState.get_national_paleodex_catalog():
		if GameState.is_legendary_species(entry.id):
			check(indexed.has(entry.id), entry.id + " has a documented approach")
	kit.free()
	for id in ["articuno","zapdos","rayquaza","mew","groudon","giratina","glaciopleur","kyogre","tyranitar","ochregeist"]:
		var hike := Trail.new()
		call_deferred("_walk",hike)
		var arrived := await hike.explore(self,id)
		check(not arrived and not get_tree().paused, id+" cancel")
	print("HABITATS SUMMARY ", records.size()," routes, ",rooms," entrances, ",total," rift departures, ",indexed.size()," postgame departures, ",checks," checks, ",failures," failures")
	get_tree().quit(1 if failures else 0)


func _walk(hike: Control) -> void:
	await get_tree().process_frame
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.pressed = true
	hike._input(key)
	for i in 10: await get_tree().process_frame
	check(hike.tile == hike.start + Vector2i.UP, hike.species+" walk")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://.godot/atlas_"+hike.species+".png")
	key.keycode = KEY_ESCAPE
	hike._input(key)
