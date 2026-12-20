extends Node

## Overworld Route, 5-Region Kindle Isles Archipelago Graph & Ferry Hub Autoload
## (res://autoload/overworld_manager.gd).
##
## Loads `res://data/world_map_graph.json` as the single source of truth for:
##  - All 5 Archipelago Regions (Central Main Isle + 4 Outer Shrine Isles:
##    storm_crest_atoll, cinder_crag_chain, fernhollow_cay, obsidian_reach)
##  - All 33 non-overlapping map nodes (Towns/Hubs, Extra Buildings, 10 3-Head Boss Shrines,
##    Rift/Post-Game Facilities, and all 5 Ferry Docks)
##  - Basalt Haven Ferry Dock & Outer Isle Ferry routes + 1-click direct Fast Travel
##  - Cross-island sea-channel & basalt-bridge route graph for RoamingLegendaryManager
##  - Unified `route_changed(new_route_id, used_fast_travel)` events

signal route_changed(new_route_id: String, used_fast_travel: bool)
signal ferry_departed(from_dock_id: String, to_dock_id: String, target_region_id: String)
signal island_node_discovered(node_id: String)

const WORLD_MAP_GRAPH_PATH: String = "res://data/world_map_graph.json"

var current_route_id: String = ""
var last_used_fast_travel: bool = false
var _pending_fast_travel_flag: bool = false

var _graph_loaded: bool = false
var _graph_raw: Dictionary = {}
var _canvas_size: Vector2 = Vector2(452.0, 344.0)
var _map_texture_path: String = "res://assets/ui/kindle_archipelago_5island_map.png"
var _regions: Array[Dictionary] = []
var _regions_by_id: Dictionary = {}
var _nodes: Array[Dictionary] = []
var _nodes_by_id: Dictionary = {}
var _ferry_routes: Array[Dictionary] = []
var _land_bridges: Array[Dictionary] = []
var _roamer_routes: Dictionary = {}


func _ready() -> void:
	reload_world_map_graph()
	if FastTravelManager != null:
		if FastTravelManager.has_signal("fast_travel_started") and not FastTravelManager.fast_travel_started.is_connected(_on_fast_travel_started):
			FastTravelManager.fast_travel_started.connect(_on_fast_travel_started)
		if FastTravelManager.has_signal("fast_travel_completed") and not FastTravelManager.fast_travel_completed.is_connected(_on_fast_travel_completed):
			FastTravelManager.fast_travel_completed.connect(_on_fast_travel_completed)
	if GameState != null and GameState.has_signal("current_zone_changed"):
		if not GameState.current_zone_changed.is_connected(_on_game_state_zone_changed):
			GameState.current_zone_changed.connect(_on_game_state_zone_changed)


func reload_world_map_graph() -> bool:
	_graph_loaded = false
	_graph_raw.clear()
	_regions.clear()
	_regions_by_id.clear()
	_nodes.clear()
	_nodes_by_id.clear()
	_ferry_routes.clear()
	_land_bridges.clear()
	_roamer_routes.clear()

	if not FileAccess.file_exists(WORLD_MAP_GRAPH_PATH):
		push_error("[OverworldManager] Missing %s" % WORLD_MAP_GRAPH_PATH)
		return false
	var raw := FileAccess.get_file_as_string(WORLD_MAP_GRAPH_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("[OverworldManager] Invalid JSON in %s" % WORLD_MAP_GRAPH_PATH)
		return false

	_graph_raw = (parsed as Dictionary).duplicate(true)
	var csz: Variant = _graph_raw.get("canvas_size", [452, 344])
	if csz is Array and (csz as Array).size() >= 2:
		_canvas_size = Vector2(float((csz as Array)[0]), float((csz as Array)[1]))
	_map_texture_path = str(_graph_raw.get("map_texture_path", _map_texture_path))

	for r_v in (_graph_raw.get("regions", []) as Array):
		if not (r_v is Dictionary):
			continue
		var r := (r_v as Dictionary).duplicate(true)
		var rid := str(r.get("region_id", "")).strip_edges().to_lower()
		if rid.is_empty():
			continue
		var cc: Array = r.get("camera_center", [226, 172]) as Array
		r["camera_center_vec"] = Vector2(float(cc[0]), float(cc[1])) if cc.size() >= 2 else Vector2(226.0, 172.0)
		_regions.append(r)
		_regions_by_id[rid] = r

	for n_v in (_graph_raw.get("nodes", []) as Array):
		if not (n_v is Dictionary):
			continue
		var n := (n_v as Dictionary).duplicate(true)
		var nid := str(n.get("node_id", "")).strip_edges().to_lower()
		if nid.is_empty():
			continue
		var mp: Array = n.get("map_pos", [226, 172]) as Array
		n["map_pos_vec"] = Vector2(float(mp[0]), float(mp[1])) if mp.size() >= 2 else Vector2(226.0, 172.0)
		_nodes.append(n)
		_nodes_by_id[nid] = n

	for fr_v in (_graph_raw.get("ferry_routes", []) as Array):
		if fr_v is Dictionary:
			_ferry_routes.append((fr_v as Dictionary).duplicate(true))

	for br_v in (_graph_raw.get("land_bridges", []) as Array):
		if br_v is Dictionary:
			_land_bridges.append((br_v as Dictionary).duplicate(true))

	var rr_v: Variant = _graph_raw.get("roamer_routes", {})
	if rr_v is Dictionary:
		for rk in (rr_v as Dictionary).keys():
			var clean_rk := str(rk).strip_edges().to_lower()
			var entry_v: Variant = (rr_v as Dictionary)[rk]
			if entry_v is Dictionary:
				var e := (entry_v as Dictionary).duplicate(true)
				var rmp: Array = e.get("map_pos", [226, 172]) as Array
				e["map_pos_vec"] = Vector2(float(rmp[0]), float(rmp[1])) if rmp.size() >= 2 else Vector2(226.0, 172.0)
				_roamer_routes[clean_rk] = e

	_graph_loaded = true
	return true


func ensure_graph_loaded() -> void:
	if not _graph_loaded:
		reload_world_map_graph()


func get_archipelago_canvas_size() -> Vector2:
	ensure_graph_loaded()
	return _canvas_size


func get_map_texture_path() -> String:
	ensure_graph_loaded()
	return _map_texture_path


func get_archipelago_regions() -> Array[Dictionary]:
	ensure_graph_loaded()
	return _regions.duplicate(true)


func get_region_info(region_id: String) -> Dictionary:
	ensure_graph_loaded()
	var rid := region_id.strip_edges().to_lower()
	if _regions_by_id.has(rid):
		return (_regions_by_id[rid] as Dictionary).duplicate(true)
	return {}


func get_all_map_nodes() -> Array[Dictionary]:
	ensure_graph_loaded()
	return _nodes.duplicate(true)


func get_map_node(node_id: String) -> Dictionary:
	ensure_graph_loaded()
	var nid := node_id.strip_edges().to_lower()
	if _nodes_by_id.has(nid):
		return (_nodes_by_id[nid] as Dictionary).duplicate(true)
	# Also try canonical GameState zone alias
	if GameState != null and GameState.WORLD_MAP_ZONE_ALIASES.has(nid):
		var aliased := str(GameState.WORLD_MAP_ZONE_ALIASES[nid]).strip_edges().to_lower()
		if _nodes_by_id.has(aliased):
			return (_nodes_by_id[aliased] as Dictionary).duplicate(true)
	return {}


func get_map_nodes_for_region(region_id: String) -> Array[Dictionary]:
	ensure_graph_loaded()
	var rid := region_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for n in _nodes:
		if str(n.get("region_id", "")).to_lower() == rid:
			out.append(n.duplicate(true))
	return out


func get_ferry_routes() -> Array[Dictionary]:
	ensure_graph_loaded()
	return _ferry_routes.duplicate(true)


func get_land_bridges() -> Array[Dictionary]:
	ensure_graph_loaded()
	return _land_bridges.duplicate(true)


func get_roamer_route_graph() -> Dictionary:
	ensure_graph_loaded()
	return _roamer_routes.duplicate(true)


func get_roamer_route_pos(route_id: String) -> Vector2:
	ensure_graph_loaded()
	var rk := route_id.strip_edges().to_lower()
	if _roamer_routes.has(rk):
		var e: Dictionary = _roamer_routes[rk] as Dictionary
		return e.get("map_pos_vec", Vector2(226.0, 172.0)) as Vector2
	return Vector2(226.0, 172.0)


func is_node_discovered(node_id: String) -> bool:
	ensure_graph_loaded()
	var nid := node_id.strip_edges().to_lower()
	if not _nodes_by_id.has(nid):
		return false
	if nid in ["fernhollow", "basalt_haven", "basalt_haven_ferry_dock"]:
		return true
	if GameState == null:
		return true
	if GameState.is_zone_visited(nid) or bool(GameState.get_flag("map_discovered_%s" % nid, false)):
		return true
	# Discover civic hubs once their adjacent Central Main Isle settlements are visited
	match nid:
		"kindle_museum":
			return GameState.is_zone_visited("frosthearth") or GameState.is_zone_visited("tideglass_cove") or GameState.is_zone_visited("basalt_haven")
		"fuse_crucible":
			return GameState.is_zone_visited("basalt_haven") or GameState.is_zone_visited("sparkcrag")
		"proving_pit":
			return GameState.is_zone_visited("fernhollow") or GameState.is_zone_visited("rimwatch_camp")
		"worldhearth_observatory":
			return GameState.is_zone_visited("geyserwind_hall") or GameState.is_zone_visited("tideglass_cove") or GameState.main_story_act >= 3
		"obsidian_ossuary":
			return GameState.is_zone_visited("obsidian_reach_dock") or bool(GameState.get_flag("orin_echoes_accord_dispatched", false)) or GameState.main_story_act >= 3
		_:
			var node: Dictionary = _nodes_by_id[nid] as Dictionary
			var bid := str(node.get("boss_id", "")).strip_edges().to_lower()
			if not bid.is_empty() and GameState.is_triple_fusion_unlocked(bid):
				return true
			var reg_id := str(node.get("region_id", ""))
			if reg_id != "central_main_isle":
				var r_info := get_region_info(reg_id)
				var dock_id := str(r_info.get("dock_node_id", ""))
				if not dock_id.is_empty() and (GameState.is_zone_visited(dock_id) or bool(GameState.get_flag("map_discovered_%s" % dock_id, false))):
					return true
			return false


func discover_node(node_id: String, auto_save: bool = false) -> bool:
	ensure_graph_loaded()
	var nid := node_id.strip_edges().to_lower()
	if not _nodes_by_id.has(nid):
		return false
	if GameState != null:
		GameState.mark_zone_visited(nid, true, false)
		GameState.set_flag("map_discovered_%s" % nid, true, false)
		if auto_save:
			GameState.save_game()
	island_node_discovered.emit(nid)
	return true


func discover_all_archipelago_nodes(auto_save: bool = false) -> void:
	ensure_graph_loaded()
	for n in _nodes:
		var nid := str(n.get("node_id", ""))
		if GameState != null and not nid.is_empty():
			GameState.mark_zone_visited(nid, false, false)
			GameState.set_flag("map_discovered_%s" % nid, true, false)
	if auto_save and GameState != null:
		GameState.save_game()


func get_ferry_destinations(from_dock_id: String = "basalt_haven_ferry_dock") -> Array[Dictionary]:
	ensure_graph_loaded()
	var src := from_dock_id.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for fr in _ferry_routes:
		var a := str(fr.get("from_dock", "")).to_lower()
		var b := str(fr.get("to_dock", "")).to_lower()
		var dest_id := b if a == src else (a if b == src else "")
		if dest_id.is_empty():
			continue
		var dest_node := get_map_node(dest_id)
		if dest_node.is_empty():
			continue
		dest_node["ferry_label"] = str(fr.get("label", dest_node.get("display_name", dest_id)))
		dest_node["discovered"] = is_node_discovered(dest_id)
		out.append(dest_node)
	return out


func can_fast_travel_to_node(node_id: String) -> bool:
	ensure_graph_loaded()
	var node := get_map_node(node_id)
	if node.is_empty():
		return false
	if not bool(node.get("can_fast_travel", true)):
		return false
	if GameState != null and (GameState.fast_travel_locked or bool(GameState.get_flag("fast_travel_locked", false))):
		return false
	return is_node_discovered(str(node["node_id"]))


func fast_travel_to_node(
	node_id: String,
	host_node: Node = null,
	perform_scene_change: bool = true,
	skip_animation_wait: bool = false
) -> Dictionary:
	## Direct 1-click Fast Travel to any discovered node across all 5 islands (shrines,
	## Kindle Museum, Fuse Crucible, Rift Facilities, Towns & Ferry Docks)!
	ensure_graph_loaded()
	var node := get_map_node(node_id)
	if node.is_empty():
		return { "ok": false, "reason": "unknown_node" }
	var nid := str(node["node_id"])
	if not can_fast_travel_to_node(nid):
		return { "ok": false, "reason": "undiscovered_or_locked", "node_id": nid }

	var dest_name := str(node.get("display_name", nid))
	var scene_path := str(node.get("scene_path", "res://scenes/overworld/basalt_haven.tscn"))
	var spawn_id := str(node.get("spawn_id", "DefaultSpawn"))

	if GameState != null:
		GameState.mark_zone_visited(nid, true, false)
		GameState.current_zone_id = nid
		GameState.pending_warp_spawn_id = spawn_id
	if AudioManager != null:
		AudioManager.play_sfx("conduit_arrive", 0.05, -2.0)

	notify_route_changed(nid, true)

	if perform_scene_change and not scene_path.is_empty() and ResourceLoader.exists(scene_path):
		if is_inside_tree() and get_tree() != null:
			get_tree().paused = false
		if GameState != null and GameState.has_method("transition_to_scene") and not skip_animation_wait:
			GameState.call_deferred("transition_to_scene", scene_path, spawn_id, 0.16)
		elif is_inside_tree() and get_tree() != null:
			get_tree().change_scene_to_file(scene_path)

	return {
		"ok": true,
		"node_id": nid,
		"region_id": str(node.get("region_id", "central_main_isle")),
		"display_name": dest_name,
		"scene_path": scene_path,
		"spawn_id": spawn_id,
	}


func board_ferry_to_island(target_region_or_dock_id: String, perform_scene_change: bool = true) -> Dictionary:
	ensure_graph_loaded()
	var key := target_region_or_dock_id.strip_edges().to_lower()
	var dock_id := key
	if _regions_by_id.has(key):
		dock_id = str((_regions_by_id[key] as Dictionary).get("dock_node_id", ""))
	var dock_node := get_map_node(dock_id)
	if dock_node.is_empty():
		return { "ok": false, "reason": "unknown_dock" }
	var from_dock := "basalt_haven_ferry_dock"
	discover_node(dock_id, false)
	ferry_departed.emit(from_dock, dock_id, str(dock_node.get("region_id", "")))
	return fast_travel_to_node(dock_id, null, perform_scene_change, true)


func _on_fast_travel_started(_zone_id: String, _dest_name: String) -> void:
	_pending_fast_travel_flag = true


func _on_fast_travel_completed(zone_id: String, _scene_path: String, _spawn_id: String) -> void:
	_pending_fast_travel_flag = false
	notify_route_changed(zone_id, true)


func _on_game_state_zone_changed(zone_id: String) -> void:
	var was_ft := _pending_fast_travel_flag
	_pending_fast_travel_flag = false
	notify_route_changed(zone_id, was_ft)


func notify_route_changed(new_route_id: String, used_fast_travel: bool = false) -> void:
	var clean_id := new_route_id.strip_edges().to_lower()
	if clean_id.is_empty():
		return
	if clean_id == current_route_id and used_fast_travel == last_used_fast_travel:
		return
	current_route_id = clean_id
	last_used_fast_travel = used_fast_travel
	route_changed.emit(clean_id, used_fast_travel)
