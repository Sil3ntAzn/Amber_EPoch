extends Node

## Comprehensive Region-by-Region Live Scene, Portal, Spawn, Collision, NPC & Visual Glitch Auditor
## Loads EVERY overworld town/route, Fusion Archipelago zone, landmark, POI, League chamber,
## legendary sanctuary, interior, and all 8 Gym arenas inside live Godot to detect real bugs!

const SECTION_DIRS: Array[Dictionary] = [
	{ "section": "OVERWORLD_MAIN", "dir": "res://scenes/overworld", "prefix": "", "exclude_prefix": "fusion_" },
	{ "section": "FUSION_ARCHIPELAGO", "dir": "res://scenes/overworld", "prefix": "fusion_", "exclude_prefix": "" },
	{ "section": "LANDMARKS", "dir": "res://scenes/landmarks", "prefix": "", "exclude_prefix": "" },
	{ "section": "POIS", "dir": "res://scenes/pois", "prefix": "", "exclude_prefix": "" },
	{ "section": "LEAGUE_CHAMBERS", "dir": "res://overworld/chambers", "prefix": "", "exclude_prefix": "" },
	{ "section": "SANCTUARIES", "dir": "res://overworld/sanctuaries", "prefix": "", "exclude_prefix": "" },
	{ "section": "OVERWORLD_INTERIORS", "dir": "res://overworld/interiors", "prefix": "", "exclude_prefix": "" },
	{ "section": "SCENES_INTERIORS", "dir": "res://scenes/interiors", "prefix": "", "exclude_prefix": "" },
	{ "section": "PLAYER_HOUSE", "dir": "res://scenes/interior", "prefix": "", "exclude_prefix": "" },
]

const EXTRA_SCENES: Array[Dictionary] = [
	{ "section": "LEAGUE_HUB", "path": "res://overworld/epoch_citadel_hub.tscn" },
	{ "section": "LEAGUE_HUB", "path": "res://overworld/apex_observatory.tscn" },
	{ "section": "OVERWORLD_INTERIORS", "path": "res://overworld/valencius_lab_interior.tscn" },
	{ "section": "OVERWORLD_INTERIORS", "path": "res://overworld/amber_arcade_interior.tscn" },
	{ "section": "OVERWORLD_INTERIORS", "path": "res://overworld/amber_preserve_lobby.tscn" },
	{ "section": "OVERWORLD_INTERIORS", "path": "res://overworld/amber_preserve_dome.tscn" },
	{ "section": "OVERWORLD_INTERIORS", "path": "res://overworld/fossil_nursery_interior.tscn" },
	{ "section": "OVERWORLD_INTERIORS", "path": "res://overworld/hidden_grotto_interior.tscn" },
	{ "section": "OVERWORLD_MAIN", "path": "res://scenes/fernhollow_camp.tscn" },
	{ "section": "OVERWORLD_MAIN", "path": "res://scenes/overworld.tscn" },
]

const SKIP_PROP_SCENES: PackedStringArray = [
	"res://scenes/pois/TrophyPlaqueProp.tscn",
	"res://scenes/overworld/CanonLegendaryDomain.tscn",
]

var _bugs: Array[Dictionary] = []
var _warns: Array[Dictionary] = []
var _scene_spawns: Dictionary = {} # scene_path -> Array[String]
var _portal_links: Array[Dictionary] = [] # { from, portal, to, spawn, kind }
var _scenes_tested: int = 0


func _bug(section: String, scene_path: String, msg: String) -> void:
	_bugs.append({ "section": section, "scene": scene_path, "msg": msg })
	print("  [BUG]  [%s] %s :: %s" % [section, scene_path.get_file(), msg])


func _warn(section: String, scene_path: String, msg: String) -> void:
	_warns.append({ "section": section, "scene": scene_path, "msg": msg })
	print("  [WARN] [%s] %s :: %s" % [section, scene_path.get_file(), msg])


func _ready() -> void:
	call_deferred("_run_audit")


func _collect_scenes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for cfg in SECTION_DIRS:
		var dir_path: String = str(cfg["dir"])
		var pref: String = str(cfg["prefix"])
		var ex_pref: String = str(cfg["exclude_prefix"])
		var d := DirAccess.open(dir_path)
		if d == null:
			continue
		var files: Array[String] = []
		d.list_dir_begin()
		var fname := d.get_next()
		while not fname.is_empty():
			if not d.current_is_dir() and fname.ends_with(".tscn"):
				files.append(fname)
			fname = d.get_next()
		d.list_dir_end()
		files.sort()
		for f in files:
			if not pref.is_empty() and not f.begins_with(pref):
				continue
			if not ex_pref.is_empty() and f.begins_with(ex_pref):
				continue
			var full := dir_path.path_join(f)
			if SKIP_PROP_SCENES.has(full) or seen.has(full):
				continue
			seen[full] = true
			out.append({ "section": str(cfg["section"]), "path": full })
	for ex in EXTRA_SCENES:
		var p := str(ex["path"])
		if ResourceLoader.exists(p) and not seen.has(p):
			seen[p] = true
			out.append(ex)
	return out


func _walk_nodes(root: Node, out: Array[Node]) -> void:
	out.append(root)
	for ch in root.get_children():
		_walk_nodes(ch, out)


func _is_gameplay_node_visible(n: Node) -> bool:
	var cur: Node = n
	while cur != null:
		if cur is CanvasItem and not (cur as CanvasItem).visible:
			return false
		if cur is Node3D and not (cur as Node3D).visible:
			return false
		cur = cur.get_parent()
	return true


func _collect_spawn_names(root: Node) -> Array[String]:
	var names: Array[String] = []
	var all_nodes: Array[Node] = []
	_walk_nodes(root, all_nodes)
	for n in all_nodes:
		if n is Marker2D or n is Marker3D:
			var nm := str(n.name)
			if not names.has(nm):
				names.append(nm)
			var low := nm.to_lower()
			if not names.has(low):
				names.append(low)
		elif n.is_in_group("spawn_points") or n.is_in_group("spawns"):
			var nm2 := str(n.name)
			if not names.has(nm2):
				names.append(nm2)
	return names


func _check_player_physics(section: String, spath: String, inst: Node, player: Node) -> void:
	if not (player is CharacterBody2D):
		return
	var pb := player as CharacterBody2D
	# Check if player is trapped on all 4 cardinal directions
	var blocked_dirs := 0
	var dirs := [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]
	for d in dirs:
		var col := pb.move_and_collide(d, true)
		if col != null:
			blocked_dirs += 1
	if blocked_dirs == 4:
		_bug(section, spath, "PLAYER SPAWN TRAPPED! All 4 cardinal directions blocked at %s" % str(pb.global_position.round()))

	# Check if player is stuck with movement_locked and no active dialogue/cutscene
	var has_active_dlg := get_tree().get_nodes_in_group("active_dialogue").size() > 0 or (inst.find_child("*Dialogue*", true, false) != null)
	if pb.has_method("is_movement_locked") and bool(pb.call("is_movement_locked")) and not has_active_dlg:
		# Note: Some opening scenes intentionally run an arrival cutscene (e.g., apex_observatory, basalt_haven on fresh save)
		var base := spath.get_file()
		if not (base in ["apex_observatory.tscn", "player_bedroom_interior.tscn", "player_house_2f.tscn"]):
			_warn(section, spath, "Player movement_locked=true immediately on load (no active dialogue)")

	# Check map/room bounds if exposed
	if inst is OverworldZone2D:
		var oz := inst as OverworldZone2D
		if "map_size" in oz:
			var ms: Vector2 = oz.get("map_size")
			if ms.x > 32.0 and ms.y > 32.0:
				var ppos := pb.global_position
				if ppos.x < 0.0 or ppos.y < 0.0 or ppos.x > ms.x or ppos.y > ms.y:
					_bug(section, spath, "Player spawned OUT OF BOUNDS at %s (map_size=%s)" % [str(ppos.round()), str(ms)])
	elif inst is BuildingInterior:
		var bi := inst as BuildingInterior
		var rrect: Rect2 = bi.get_room_rect()
		if rrect.size.x > 16.0 and not rrect.grow(16.0).has_point(pb.position):
			_bug(section, spath, "Player spawned OUTSIDE room_rect %s at %s" % [str(rrect), str(pb.position.round())])


func _audit_scene(section: String, spath: String) -> void:
	_scenes_tested += 1
	# Clear transient GameState flags that could redirect exits or block spawns
	if "pending_spawn_id" in GameState:
		GameState.set("pending_spawn_id", "")
	if "next_spawn_id" in GameState:
		GameState.set("next_spawn_id", "")
	if "pending_facing_direction" in GameState:
		GameState.set("pending_facing_direction", Vector2.ZERO)
	GameState.last_building_exit = {
		"scene_path": "res://scenes/overworld/basalt_haven.tscn",
		"position": Vector2(180.0, 220.0),
		"facing": Vector2.DOWN,
	}

	var packed: Resource = ResourceLoader.load(spath)
	if packed == null or not (packed is PackedScene):
		_bug(section, spath, "Failed to load PackedScene!")
		return
	var inst: Node = (packed as PackedScene).instantiate()
	if inst == null:
		_bug(section, spath, "Failed to instantiate scene!")
		return
	add_child(inst)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	# 1. Collect spawn markers for cross-region link verification
	_scene_spawns[spath] = _collect_spawn_names(inst)

	# 2. Walk every node in scene
	var all_nodes: Array[Node] = []
	_walk_nodes(inst, all_nodes)

	var player: Node = null
	var buildings: Array[OverworldBuilding] = []
	var portals: Array[Node] = []
	var npcs_2d: Array[Node2D] = []
	var cameras: Array[Camera2D] = []
	var has_exit := false
	var null_sprite2d_count := 0
	var linear_sprite2d_names: Array[String] = []
	var vex_leak_labels: Array[String] = []
	var debug_rect_portals: Array[String] = []

	for n in all_nodes:
		if n is OverworldPlayer or (player == null and n.is_in_group("player")):
			player = n
		if n is Camera2D:
			cameras.append(n as Camera2D)
		if n is OverworldBuilding:
			var b := n as OverworldBuilding
			buildings.append(b)
			var tpath := str(b.interior_scene_path).strip_edges()
			if not tpath.is_empty():
				if not ResourceLoader.exists(tpath):
					_bug(section, spath, "Building '%s' interior_scene_path MISSING: '%s'" % [b.name, tpath])
				else:
					_portal_links.append({ "from": spath, "portal": "Building:" + str(b.name), "to": tpath, "spawn": "", "kind": "building" })
			var btitle := str(b.building_title)
			if btitle.contains("Rory") or btitle.contains("RORY"):
				vex_leak_labels.append("Building(%s):'%s'" % [b.name, btitle])
		if n is InteriorManager and n.has_method("exit_to_overworld"):
			has_exit = true # Legacy 3D room scenes expose their return signal through this child.
		if n is ZoneTransitionPortal:
			var zp := n as ZoneTransitionPortal
			portals.append(zp)
			has_exit = true
			if zp.show_debug_rect:
				debug_rect_portals.append(str(zp.name))
			var tp := str(zp.target_scene_path).strip_edges()
			if tp.is_empty():
				_bug(section, spath, "ZoneTransitionPortal '%s' has EMPTY target_scene_path!" % zp.name)
			elif not ResourceLoader.exists(tp):
				_bug(section, spath, "ZoneTransitionPortal '%s' target MISSING: '%s'" % [zp.name, tp])
			else:
				_portal_links.append({ "from": spath, "portal": str(zp.name), "to": tp, "spawn": str(zp.target_spawn_id).strip_edges(), "kind": "zone_portal" })
		elif n is OverworldWarp:
			var ow := n as OverworldWarp
			portals.append(ow)
			has_exit = true
			if ow.show_debug_rect:
				debug_rect_portals.append(str(ow.name))
			var tp2 := str(ow.target_scene_path).strip_edges()
			if tp2.is_empty():
				_bug(section, spath, "OverworldWarp '%s' has EMPTY target_scene_path!" % ow.name)
			elif not ResourceLoader.exists(tp2):
				_bug(section, spath, "OverworldWarp '%s' target MISSING: '%s'" % [ow.name, tp2])
			else:
				_portal_links.append({ "from": spath, "portal": str(ow.name), "to": tp2, "spawn": str(ow.target_spawn_id).strip_edges(), "kind": "warp" })
		elif n is ConduitFerryTerminal:
			var ft := n as ConduitFerryTerminal
			has_exit = true
			var ftp := str(ft.destination_scene_path).strip_edges()
			if not ftp.is_empty() and not ResourceLoader.exists(ftp):
				_bug(section, spath, "ConduitFerryTerminal '%s' destination MISSING: '%s'" % [ft.name, ftp])
			elif not ftp.is_empty():
				_portal_links.append({ "from": spath, "portal": "Ferry:" + str(ft.name), "to": ftp, "spawn": str(ft.destination_spawn_id).strip_edges(), "kind": "ferry" })
		elif n.name.to_lower().contains("exitpad") or n.name.to_lower().contains("exit_pad") or n.name.to_lower().contains("returnpad") or n.name.to_lower().contains("door_exit"):
			has_exit = true

		# Collect NPCs & Trainers for overlap / out-of-bounds checks
		if n is Node2D and (n is OverworldTrainer or n is ApexWardenNPC or n is StoryNPC or n is TownWalkerNPC or n is DynamicLoreNPC or n is RivalVexOverworldEncounter or n is OverworldSuperbossNPC or n is BerryGardenerNPC or n is BerryStallNPC or n is BicycleMechanicNPC):
			if _is_gameplay_node_visible(n):
				npcs_2d.append(n as Node2D)

		# Visual checks: null textures / linear filter on Sprite2D (only when scene isn't hidden under HD2D mirror)
		if n is Sprite2D and _is_gameplay_node_visible(n):
			var s2 := n as Sprite2D
			if s2.texture == null and not s2.name.to_lower().contains("shadow") and not s2.name.to_lower().contains("fx") and not s2.name.to_lower().contains("flash"):
				null_sprite2d_count += 1
			if s2.texture != null and s2.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR:
				linear_sprite2d_names.append(str(s2.name))

		# Check visible Labels for hardcoded 'Vex' leak (rival name set to 'Silver'!)
		if n is Label and _is_gameplay_node_visible(n):
			var ltxt := str((n as Label).text)
			if (ltxt.contains("Rory") or ltxt.contains("RORY")) and not ltxt.to_lower().contains("convex"):
				# Exclude regex/code debug strings
				vex_leak_labels.append("Label(%s):'%s'" % [n.name, ltxt.left(48)])

	# 3. Check player & physics
	var is_3d_landmark := (inst is LandmarkStageBase) or (inst is Node3D)
	if player == null and not is_3d_landmark:
		_bug(section, spath, "No OverworldPlayer found in 2D playable scene!")
	elif player != null:
		_check_player_physics(section, spath, inst, player)
		# Check if a touch-triggered portal directly overlaps player's initial spawn!
		if player is Node2D:
			var ppos := (player as Node2D).global_position
			for pt in portals:
				if pt is Area2D:
					var req_i := bool(pt.get("require_interact")) if "require_interact" in pt else true
					if not req_i and (pt as Node2D).global_position.distance_to(ppos) < 8.0:
						_warn(section, spath, "Touch-portal '%s' spawns directly on top of player (%s)!" % [pt.name, str(ppos.round())])

	# 4. Check exit / soft-lock for interiors, sanctuaries, chambers
	if inst is BuildingInterior:
		var bi := inst as BuildingInterior
		if bi.exit_pad != null:
			has_exit = true
		var fb := str(bi.fallback_exit_scene).strip_edges()
		if not fb.is_empty() and not ResourceLoader.exists(fb):
			_bug(section, spath, "BuildingInterior fallback_exit_scene MISSING: '%s'" % fb)
	if inst is LandmarkStageBase:
		has_exit = true # LandmarkStageBase has ESC/Return exit wired by base class
	if (section in ["OVERWORLD_INTERIORS", "SCENES_INTERIORS", "PLAYER_HOUSE", "LEAGUE_CHAMBERS", "SANCTUARIES"]) and not has_exit:
		# Check if script defines an exit method or ESC return handler
		var has_exit_method := inst.has_method("exit_to_overworld") or inst.has_method("request_recall") or inst.has_method("exit_interior") or inst.has_method("return_to_overworld") or inst.has_method("_exit_to_overworld") or inst.has_method("exit_sanctuary") or inst.has_method("exit_domain")
		if not has_exit_method:
			_warn(section, spath, "Interior/Sanctuary has no obvious ExitPad/Warp or exit method (check for soft-lock!)")

	# 5. Check OverworldZone2D metadata: zone_id, habitat_id, bgm_track
	if inst is OverworldZone2D:
		var oz := inst as OverworldZone2D
		var zid := str(oz.get("zone_id")).strip_edges() if "zone_id" in oz else ""
		var hid := str(oz.get("habitat_id")).strip_edges() if "habitat_id" in oz else ""
		var bgm := str(oz.get("bgm_track")).strip_edges() if "bgm_track" in oz else ""
		if zid.is_empty():
			_warn(section, spath, "OverworldZone2D has empty zone_id")
		if not bgm.is_empty() and AudioManager != null and AudioManager.has_method("has_bgm"):
			if not AudioManager.has_bgm(bgm):
				_warn(section, spath, "OverworldZone2D bgm_track '%s' not found in AudioManager" % bgm)
		# Check building-on-building overlaps!
		for i in range(buildings.size()):
			var b1 := buildings[i]
			var r1 := Rect2(b1.global_position - b1.footprint_size * 0.5, b1.footprint_size)
			for j in range(i + 1, buildings.size()):
				var b2 := buildings[j]
				var r2 := Rect2(b2.global_position - b2.footprint_size * 0.5, b2.footprint_size)
				var inter := r1.intersection(r2)
				if inter.size.x > 6.0 and inter.size.y > 6.0:
					_bug(section, spath, "BUILDINGS OVERLAP: '%s' and '%s' overlap by %s px!" % [b1.name, b2.name, str(inter.size.round())])
			# Check if any NPC is embedded inside a building footprint!
			for npc in npcs_2d:
				if r1.grow(-4.0).has_point(npc.global_position):
					_bug(section, spath, "NPC '%s' (%s) embedded INSIDE building '%s' footprint %s!" % [npc.name, str(npc.global_position.round()), b1.name, str(r1)])

	# 6. Check duplicate/stacked NPCs (within < 10 px of each other!)
	for i in range(npcs_2d.size()):
		for j in range(i + 1, npcs_2d.size()):
			var n1 := npcs_2d[i]
			var n2 := npcs_2d[j]
			if n1.is_ancestor_of(n2) or n2.is_ancestor_of(n1):
				continue
			var dist := n1.global_position.distance_to(n2.global_position)
			if dist < 10.0:
				_bug(section, spath, "STACKED/DUPLICATE NPCs (dist=%.1fpx): '%s' and '%s' at %s!" % [dist, n1.name, n2.name, str(n1.global_position.round())])

	# 7. Check Camera2D limits
	for cam in cameras:
		if cam.limit_right <= cam.limit_left or cam.limit_bottom <= cam.limit_top:
			_bug(section, spath, "Camera2D '%s' has inverted limits (L=%d R=%d T=%d B=%d)!" % [cam.name, cam.limit_left, cam.limit_right, cam.limit_top, cam.limit_bottom])

	if not debug_rect_portals.is_empty():
		_warn(section, spath, "Debug portal rect visible in production: %s" % str(debug_rect_portals))
	if not linear_sprite2d_names.is_empty():
		_warn(section, spath, "Blurry TEXTURE_FILTER_LINEAR on Sprite2D: %s" % str(linear_sprite2d_names.slice(0, 6)))
	if not vex_leak_labels.is_empty():
		_bug(section, spath, "Custom Rival name ('Silver') bypassed — literal 'Rory' shown on: %s" % str(vex_leak_labels.slice(0, 4)))

	# Clean up scene safely
	inst.queue_free()
	await get_tree().process_frame


func _audit_all_8_gyms() -> void:
	print("\n--- AUDITING ALL 8 WARDEN TRIAL (GYM) ARENAS ---")
	var trial_ids := [
		"trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren",
		"trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka",
	]
	for tid in trial_ids:
		GameState.active_trial_id = tid
		if "pending_spawn_id" in GameState:
			GameState.set("pending_spawn_id", "")
		var packed := ResourceLoader.load("res://overworld/interiors/trial_arena_interior.tscn") as PackedScene
		if packed == null:
			_bug("GYM_ARENAS", tid, "Failed to load trial_arena_interior.tscn!")
			continue
		var inst := packed.instantiate()
		if inst is BuildingInterior:
			(inst as BuildingInterior).trial_id = tid
		add_child(inst)
		await get_tree().process_frame
		await get_tree().physics_frame
		await get_tree().physics_frame

		var all_nodes: Array[Node] = []
		_walk_nodes(inst, all_nodes)
		var warden_count := 0
		var player_node: Node = null
		var npcs: Array[Node2D] = []
		for n in all_nodes:
			if n is ApexWardenNPC:
				warden_count += 1
			if n is OverworldPlayer:
				player_node = n
			if n is Node2D and (n is ApexWardenNPC or n is OverworldTrainer or n is StoryNPC or n is DynamicLoreNPC):
				if _is_gameplay_node_visible(n):
					npcs.append(n as Node2D)
		if warden_count == 0:
			_bug("GYM_ARENAS", tid, "Gym arena missing ApexWardenNPC!")
		elif warden_count > 1:
			_bug("GYM_ARENAS", tid, "Gym arena has %d duplicate ApexWardenNPCs!" % warden_count)
		if player_node != null:
			_check_player_physics("GYM_ARENAS", tid, inst, player_node)
		for i in range(npcs.size()):
			for j in range(i + 1, npcs.size()):
				var d := npcs[i].global_position.distance_to(npcs[j].global_position)
				if d < 10.0:
					_bug("GYM_ARENAS", tid, "Stacked Gym NPCs (dist=%.1fpx): %s & %s" % [d, npcs[i].name, npcs[j].name])
		print("  [GYM] %-18s | wardens=%d | npcs=%d | player=%s" % [
			tid, warden_count, npcs.size(),
			str((player_node as Node2D).global_position.round()) if player_node is Node2D else "NONE"
		])
		inst.queue_free()
		await get_tree().process_frame


func _audit_portal_spawn_targets() -> void:
	print("\n--- CROSS-CHECKING ALL %d PORTAL / WARP / FERRY SPAWN TARGETS ---" % _portal_links.size())
	var broken_spawns := 0
	for link in _portal_links:
		var sp_id: String = str(link["spawn"]).strip_edges()
		if sp_id.is_empty():
			continue
		var target: String = str(link["to"])
		if not _scene_spawns.has(target):
			continue
		var spawns: Array = _scene_spawns[target] as Array
		# BuildingInterior / OverworldZone2D also accept generic "entry_default" / "DefaultSpawn"
		var is_generic := sp_id.to_lower() in ["entry_default", "defaultspawn", "default", "spawn", "playerspawn"]
		if not is_generic and not spawns.has(sp_id) and not spawns.has(sp_id.to_lower()):
			broken_spawns += 1
			_bug("PORTAL_LINK", str(link["from"]), "Portal '%s' -> '%s' requests missing spawn_id '%s' (available: %s)" % [
				str(link["portal"]), target.get_file(), sp_id, str(spawns.slice(0, 6))
			])
	print("  Cross-checked %d links -> %d missing spawn IDs" % [_portal_links.size(), broken_spawns])


func _audit_world_progression_and_fast_travel() -> void:
	print("\n--- AUDITING WORLD_PROGRESSION.JSON & FAST TRAVEL DESTINATIONS ---")
	if FileAccess.file_exists("res://data/world_progression.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_progression.json"))
		if parsed is Dictionary:
			var d := parsed as Dictionary
			for key in ["towns", "routes", "landmarks", "rest_houses", "pois"]:
				var arr_v: Variant = d.get(key, [])
				if not (arr_v is Array):
					continue
				for entry_v in (arr_v as Array):
					if not (entry_v is Dictionary):
						continue
					var e := entry_v as Dictionary
					var eid := str(e.get("id", "?"))
					var sp := str(e.get("scene_path", e.get("scene", ""))).strip_edges()
					if not sp.is_empty() and not ResourceLoader.exists(sp):
						_bug("WORLD_PROG", "world_progression.json", "%s '%s' points to MISSING scene '%s'" % [key, eid, sp])
	# Check FastTravelManager / GameState town warp catalog if available
	if FastTravelManager != null and FastTravelManager.has_method("get_all_destinations"):
		var dests: Variant = FastTravelManager.call("get_all_destinations")
		if dests is Array:
			for d_v in (dests as Array):
				if d_v is Dictionary:
					var dd := d_v as Dictionary
					var sp := str(dd.get("scene_path", "")).strip_edges()
					if not sp.is_empty() and not ResourceLoader.exists(sp):
						_bug("FAST_TRAVEL", "FastTravelManager", "Destination '%s' points to MISSING scene '%s'" % [str(dd.get("id", "?")), sp])


func _run_audit() -> void:
	PortedDexLoader.ensure_loaded()
	GameState.reset_new_game()
	GameState.set_rival_name("Silver")
	GameState.select_starter("kindlony", false)
	# Unlock mid/post-game flags so towns/sanctuaries show their full interactive state
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("prof_valencia_intro_done", true, false)
	GameState.set_flag("act1_mom_gear_given", true, false)
	GameState.set_flag("act1_vex_town_battle_done", true, false)

	print("========================================================================")
	print("AMBER EPOCH — FULL REGION-BY-REGION LIVE BUG & GLITCH AUDIT")
	print("========================================================================")

	var scenes := _collect_scenes()
	print("Discovered %d playable region scenes across all sections.\n" % scenes.size())
	var cur_sec := ""
	for item in scenes:
		var sec: String = str(item["section"])
		if sec != cur_sec:
			cur_sec = sec
			print("\n=== SECTION: %s ===" % cur_sec)
		await _audit_scene(sec, str(item["path"]))

	await _audit_all_8_gyms()
	_audit_portal_spawn_targets()
	_audit_world_progression_and_fast_travel()

	print("\n========================================================================")
	print("REGION AUDIT COMPLETE: %d scenes + 8 Gyms tested | %d BUGS | %d WARNINGS" % [
		_scenes_tested, _bugs.size(), _warns.size()
	])
	if not _bugs.is_empty():
		print("\n--- ALL CONFIRMED BUGS ---")
		for b in _bugs:
			print("  [BUG]  [%s] %s :: %s" % [b["section"], str(b["scene"]).get_file(), b["msg"]])
	if not _warns.is_empty():
		print("\n--- ALL WARNINGS ---")
		for w in _warns:
			print("  [WARN] [%s] %s :: %s" % [w["section"], str(w["scene"]).get_file(), w["msg"]])
	print("========================================================================")
	get_tree().quit(0)
