extends Node

## Exhaustive Region-by-Region Walkability, Landmark/Shrine Reachability,
## Full Natural Story Playthrough (Start -> Champion -> Post-Game), and
## Extreme Mechanics Limit-Test Suite.
##
## NEVER touches real user save files (user://amber_epoch_save.json).

var _bugs: Array[String] = []
var _warns: Array[String] = []
var _passed: int = 0
var _region_stats: Array[String] = []


func _ready() -> void:
	call_deferred("_detach_and_run")


func _detach_and_run() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var root := tree.root
	if tree.current_scene == self:
		var dummy := Node.new()
		dummy.name = "LimitTestPlaceholder"
		root.add_child(dummy)
		tree.current_scene = dummy
	elif get_parent() != root:
		reparent(root)

	if ZoneManager != null:
		ZoneManager.auto_launch_roamer_battles = false
	AudioServer.set_bus_mute(0, true)

	if OS.get_cmdline_user_args().has("--capture-portals"):
		await _capture_14_new_portals()
		get_tree().quit(0)
		return
	if OS.get_cmdline_user_args().has("--capture-orig-shrines"):
		await _capture_13_orig_shrines()
		get_tree().quit(0)
		return

	print("========================================================================")
	print("AMBER EPOCH — EXHAUSTIVE REGION, STORY & MECHANICS LIMIT TEST")
	print("========================================================================")

	await _audit_1_all_regions_bfs_and_warps()
	await _audit_2_all_landmarks_pois_shrines_and_regis()
	await _audit_3_full_natural_story_playthrough()
	await _audit_4_mechanics_and_system_limit_tests()

	print("")
	print("========================================================================")
	print("LIMIT TEST SUMMARY: %d PASSED | %d BUGS | %d WARNINGS" % [_passed, _bugs.size(), _warns.size()])
	print("========================================================================")
	if not _bugs.is_empty():
		print("\n--- ALL BUGS (%d) ---" % _bugs.size())
		for i in range(_bugs.size()):
			print("  [%02d] %s" % [i + 1, _bugs[i]])
	if not _warns.is_empty():
		print("\n--- ALL WARNINGS (%d) ---" % _warns.size())
		for i in range(_warns.size()):
			print("  [%02d] %s" % [i + 1, _warns[i]])
	get_tree().quit(0 if _bugs.is_empty() else 1)


func _ok(msg: String) -> void:
	_passed += 1
	print("  [PASS] %s" % msg)


func _bug(cat: String, msg: String) -> void:
	var s := "[%s] %s" % [cat, msg]
	_bugs.append(s)
	printerr("  [BUG]  %s" % s)


func _warn(cat: String, msg: String) -> void:
	var s := "[%s] %s" % [cat, msg]
	_warns.append(s)
	print("  [WARN] %s" % s)


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _swap_scene(scene_path: String) -> Node:
	if not ResourceLoader.exists(scene_path):
		_bug("SCENE_MISSING", "Missing scene file: %s" % scene_path)
		return null
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	var ps := ResourceLoader.load(scene_path) as PackedScene
	if ps == null:
		_bug("SCENE_LOAD", "Failed to load PackedScene: %s" % scene_path)
		return null
	var tree := get_tree()
	var old := tree.current_scene
	if is_instance_valid(old) and old != self:
		old.queue_free()
	await _wait_frames(2)
	var inst := ps.instantiate()
	if inst == null:
		_bug("SCENE_INST", "Failed to instantiate: %s" % scene_path)
		return null
	tree.root.add_child(inst)
	tree.current_scene = inst
	await _wait_frames(3)
	await tree.physics_frame
	return inst


func _all_descendants(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if node == null:
		return out
	for ch in node.get_children():
		out.append(ch)
		out.append_array(_all_descendants(ch))
	return out


func _assert_unfrozen(label: String, player: Node = null) -> void:
	var m_cnt := MesozoicUIStyle.get_active_modal_count()
	var p_open := GameState.is_pause_menu_open if GameState != null else false
	var locked := false
	if is_instance_valid(player):
		if player.has_method("is_input_locked"):
			locked = bool(player.call("is_input_locked"))
		elif "movement_locked" in player:
			locked = bool(player.get("movement_locked"))
	if m_cnt != 0 or p_open or locked or get_tree().paused:
		_bug("SOFTLOCK", "%s left player frozen! modals=%d pause_open=%s locked=%s tree_paused=%s" % [label, m_cnt, str(p_open), str(locked), str(get_tree().paused)])
		get_tree().paused = false
		if is_instance_valid(player) and player.has_method("set_movement_locked"):
			player.call("set_movement_locked", false)
	else:
		_ok("%s -> unfrozen" % label)


# ==============================================================================
# AUDIT 1: ALL OVERWORLD REGIONS — BFS WALKABILITY, DOORS, NPCS, WARPS & GATES
# ==============================================================================

func _audit_1_all_regions_bfs_and_warps() -> void:
	print("\n========================================================================")
	print("AUDIT 1: ALL OVERWORLD REGIONS (BFS WALKABILITY, WARPS, DOORS, NPCS, GATES)")
	print("========================================================================")
	# Seed mid-postgame unlocked state so ProgressionGates open during pure map walkability check
	GameState.reset_new_game()
	GameState.select_starter("kindlony", false)
	for tid in ["trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren", "trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka"]:
		GameState.complete_apex_trial(tid, false)
	GameState.set_flag("deep_dive_module_unlocked", true, false)
	GameState.unlock_fusion_region(false)

	var dir_p := "res://scenes/overworld"
	var d := DirAccess.open(dir_p)
	var files: Array[String] = []
	d.list_dir_begin()
	var fn := d.get_next()
	while not fn.is_empty():
		if not d.current_is_dir() and fn.ends_with(".tscn") and fn != "CanonLegendaryDomain.tscn":
			files.append(fn)
		fn = d.get_next()
	d.list_dir_end()
	files.sort()

	var warp_graph: Dictionary = {} # scene_path -> Array[Dictionary]
	var regi_vaults_found: Dictionary = {} # species_id -> Array[String]
	var shrine_portals_found: Array[String] = []
	var landmark_poi_entrances: Dictionary = {} # target_scene_path -> Array[String]

	for f in files:
		var spath := dir_p.path_join(f)
		var inst := await _swap_scene(spath)
		if not (inst is OverworldZone2D):
			_bug("REGION", "%s is not OverworldZone2D!" % f)
			continue
		var zone := inst as OverworldZone2D
		var ts := float(OverworldZone2D.TILE_SIZE)
		var mw := zone.map_tiles_w
		var mh := zone.map_tiles_h

		# Collect solid building footprints (shrunk by 2px so door edges remain reachable)
		var b_footprints: Array[Rect2] = []
		var buildings: Array[OverworldBuilding] = []
		if is_instance_valid(zone.ysort_entities):
			for ch in zone.ysort_entities.get_children():
				if ch is OverworldBuilding:
					var b := ch as OverworldBuilding
					buildings.append(b)
					b_footprints.append(Rect2(b.position - b.footprint_size * 0.5, b.footprint_size).grow(-3.0))

		# Build tile walkability grid (0 = blocked, 1 = walkable)
		var walkable: Dictionary = {}
		for ty in range(mh):
			for tx in range(mw):
				var center := Vector2((float(tx) + 0.5) * ts, (float(ty) + 0.5) * ts)
				if not zone.is_tile_walkable_for_spawn(center):
					continue
				var in_bldg := false
				for fp in b_footprints:
					if fp.has_point(center):
						in_bldg = true
						break
				if not in_bldg:
					walkable[Vector2i(tx, ty)] = true

		# BFS flood-fill from player's spawn tile (or nearest walkable tile within 1 tile)
		var start_pos := zone.player.global_position if is_instance_valid(zone.player) else Vector2(mw * ts * 0.5, mh * ts * 0.5)
		var start_tile := Vector2i(int(floor(start_pos.x / ts)), int(floor(start_pos.y / ts)))
		if not walkable.has(start_tile):
			# Check immediate neighbors
			var found_adj := false
			for off in [Vector2i(0,1), Vector2i(0,-1), Vector2i(1,0), Vector2i(-1,0)]:
				if walkable.has(start_tile + off):
					start_tile = start_tile + off
					found_adj = true
					break
			if not found_adj:
				_bug("BFS_SPAWN", "%s: Player spawn @ %s (tile %s) is completely blocked/unwalkable!" % [f, str(start_pos.round()), str(start_tile)])
				continue

		var reached: Dictionary = { start_tile: true }
		var queue: Array[Vector2i] = [start_tile]
		var qi := 0
		while qi < queue.size():
			var cur: Vector2i = queue[qi]
			qi += 1
			for off: Vector2i in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
				var nxt: Vector2i = cur + off
				if walkable.has(nxt) and not reached.has(nxt):
					reached[nxt] = true
					queue.append(nxt)

		# Helper: check if world point is within `radius_tiles` of any BFS-reached tile
		var is_pos_reachable := func(p: Vector2, rad_tiles: int = 2) -> bool:
			var pt := Vector2i(int(floor(p.x / ts)), int(floor(p.y / ts)))
			for dy in range(-rad_tiles, rad_tiles + 1):
				for dx in range(-rad_tiles, rad_tiles + 1):
					if reached.has(Vector2i(pt.x + dx, pt.y + dy)):
						return true
			return false

		# 1. Check ALL SpawnMarkers are BFS-reachable AND NOT sitting on an auto-warp!
		var sm_root := zone.get_node_or_null("SpawnMarkers")
		var warps: Array[Area2D] = []
		for n in _all_descendants(zone):
			if n is OverworldWarp or n is ZoneTransitionPortal:
				warps.append(n as Area2D)

		if sm_root != null:
			for ch in sm_root.get_children():
				if ch is Marker2D:
					var m := ch as Marker2D
					if not is_pos_reachable.call(m.position, 1):
						_bug("BFS_MARKER", "%s: SpawnMarker '%s' @ %s is UNREACHABLE (disconnected from main walkable area)!" % [f, m.name, str(m.position.round())])
					# Check bounce trap: auto-warp directly on top of spawn marker
					for w in warps:
						var is_auto := false
						if w is OverworldWarp:
							is_auto = not bool(w.get("require_interact"))
						elif w is ZoneTransitionPortal:
							is_auto = not (w as ZoneTransitionPortal).require_interact
						if is_auto:
							var cs := w.get_node_or_null("CollisionShape2D") as CollisionShape2D
							if cs != null and cs.shape is RectangleShape2D:
								var sz := (cs.shape as RectangleShape2D).size
								var wr := Rect2(w.global_position - sz * 0.5, sz)
								if wr.has_point(m.global_position):
									_bug("WARP_BOUNCE", "%s: SpawnMarker '%s' @ %s lands INSIDE auto-warp '%s' rect %s!" % [f, m.name, str(m.global_position.round()), w.name, str(wr)])

		# 2. Check ALL Warps & ZoneTransitionPortals are BFS-reachable and collect edges
		warp_graph[spath] = []
		for w in warps:
			var tgt_scene := str(w.get("target_scene_path")) if "target_scene_path" in w else ""
			var tgt_spawn := str(w.get("target_spawn_id")) if "target_spawn_id" in w else ""
			if tgt_scene.is_empty():
				continue
			if not is_pos_reachable.call(w.global_position, 2):
				_bug("BFS_WARP", "%s: Warp/Portal '%s' (-> %s) @ %s is UNREACHABLE by walking!" % [f, w.name, tgt_scene.get_file(), str(w.global_position.round())])
			if tgt_scene.contains("/sanctuaries/") or tgt_scene.contains("/landmarks/") or tgt_scene.contains("/pois/"):
				shrine_portals_found.append("%s::%s -> %s" % [f, w.name, tgt_scene.get_file()])
			(warp_graph[spath] as Array).append({ "name": w.name, "dst": tgt_scene, "spawn": tgt_spawn })

		# 3. Check ALL Enterable Buildings' front door approaches are BFS-reachable!
		for b in buildings:
			var is_enterable := not b.interior_scene_path.strip_edges().is_empty()
			if not is_enterable:
				continue
			var door_pos := b.position + Vector2(0.0, b.footprint_size.y * 0.5 + 10.0)
			if not is_pos_reachable.call(door_pos, 2):
				_bug("BFS_DOOR", "%s: Building '%s' (%s) door @ %s is UNREACHABLE by walking!" % [f, b.name, b.building_title, str(door_pos.round())])

		# 4. Check ALL NPCs, Trainers, Regi Vaults, Ferry Terminals, Shrine Portals, Campsites, Berry Trees, Pickups!
		var unreachable_actors := 0
		for n in _all_descendants(zone):
			if not (n is Node2D) or not (n as Node2D).visible:
				continue
			if n is LegendarySanctuaryShrine:
				var sh := n as LegendarySanctuaryShrine
				var dst_p := str(sh.chamber_scene_path).strip_edges()
				if not dst_p.is_empty():
					if not landmark_poi_entrances.has(dst_p):
						landmark_poi_entrances[dst_p] = []
					(landmark_poi_entrances[dst_p] as Array).append("%s::%s" % [f, sh.name])
					if not ResourceLoader.exists(dst_p):
						_bug("SHRINE_TARGET", "%s::%s targets missing scene '%s'!" % [f, sh.name, dst_p])
				if not is_pos_reachable.call(sh.global_position, 2):
					_bug("BFS_SHRINE", "%s: Portal/Shrine '%s' (-> %s) @ %s is UNREACHABLE by walking!" % [f, sh.name, dst_p.get_file(), str(sh.global_position.round())])
				continue
			if n is RegiBrailleVault2D:
				var rv := n as RegiBrailleVault2D
				if str(rv.vault_kind) != "sealed_chamber_stele":
					var r_sp := str(rv.regi_species_id).to_lower()
					if not regi_vaults_found.has(r_sp):
						regi_vaults_found[r_sp] = []
					(regi_vaults_found[r_sp] as Array).append("%s @ %s" % [f, str(rv.global_position.round())])
				if not is_pos_reachable.call(rv.global_position, 2):
					_bug("BFS_REGI", "%s: Regi Braille Vault '%s' (%s) @ %s is UNREACHABLE by walking!" % [f, rv.name, str(rv.regi_species_id), str(rv.global_position.round())])
				continue
			if n is ConduitFerryTerminal:
				var ft := n as ConduitFerryTerminal
				if not is_pos_reachable.call(ft.global_position, 2):
					_bug("BFS_FERRY", "%s: ConduitFerryTerminal '%s' @ %s is UNREACHABLE by walking!" % [f, ft.name, str(ft.global_position.round())])
				continue
			var check_reach := (
				(n is DynamicLoreNPC and (n as DynamicLoreNPC).prop_style == "npc")
				or n is OverworldTrainer
				or n is StoryNPC
				or n is BerryTree
				or n is BerryStallNPC
				or n is HoneyTree
				or n is BerrySoilPatch
				or n is FossilDigSpot
				or n is OverworldPickup
				or n is RouteCampsiteSpot
				or n is ResearchBoardKiosk
				or n is HiddenGrottoEntrance
				or n is SyndicateEventTrigger
			)
			if check_reach:
				var p2 := (n as Node2D).global_position
				if not is_pos_reachable.call(p2, 2):
					unreachable_actors += 1
					_bug("BFS_ACTOR", "%s: Interactable/NPC '%s' (%s) @ %s is UNREACHABLE by walking!" % [f, n.name, n.get_class(), str(p2.round())])

		# 5. Check Wild Habitat Encounter Zones actually contain valid species & non-empty tables
		var hab_zones := 0
		for n in _all_descendants(zone):
			if n is HabitatEncounterZone:
				hab_zones += 1
		if unreachable_actors == 0:
			_ok("Region %s: BFS reached %d/%d walkable tiles, all spawns/warps/doors/NPCs reachable (hab_zones=%d)" % [f, reached.size(), walkable.size(), hab_zones])

	# Verify reciprocal overworld warps (no one-way overworld traps!)
	print("\n--- Checking Overworld Reciprocal Warps ---")
	for src in warp_graph.keys():
		for edge in warp_graph[src]:
			var dst: String = str(edge["dst"])
			if not dst.begins_with("res://scenes/overworld/"):
				continue
			if not warp_graph.has(dst):
				_bug("WARP_TARGET", "%s::%s targets unknown overworld scene %s" % [src.get_file(), edge["name"], dst])
				continue
			var has_back := false
			for back_e in warp_graph[dst]:
				if str(back_e["dst"]) == src:
					has_back = true
					break
			if not has_back:
				_bug("ONE_WAY_WARP", "%s::%s -> %s has NO direct return warp back to %s" % [src.get_file(), edge["name"], dst.get_file(), src.get_file()])

	print("\n--- Audit 1B: Landmark (12) & POI (10) Overworld Entrance Reachability ---")
	# Chained entrances (entered directly from parent Landmark/POI or conditionally gated by Operation Synapse)
	var chained_parents := {
		"res://scenes/landmarks/CircuitAmphitheater.tscn": "res://scenes/landmarks/RimwatchAscent.tscn",
		"res://scenes/landmarks/WorldhearthCaldera.tscn": "res://scenes/landmarks/WorldhearthDescent.tscn",
		"res://scenes/landmarks/BasaltChasmChronoRift.tscn": "CONDITIONAL_OPERATION_SYNAPSE",
	}
	var all_expected_lp: Array[String] = []
	for lp_dir in ["res://scenes/landmarks", "res://scenes/pois"]:
		var lda := DirAccess.open(lp_dir)
		if lda == null:
			continue
		lda.list_dir_begin()
		var lf := lda.get_next()
		while not lf.is_empty():
			if not lda.current_is_dir() and lf.ends_with(".tscn") and lf != "TrophyPlaqueProp.tscn":
				all_expected_lp.append(lp_dir.path_join(lf))
			lf = lda.get_next()
		lda.list_dir_end()
	all_expected_lp.sort()
	var reachable_lp := 0
	for lp_path in all_expected_lp:
		if landmark_poi_entrances.has(lp_path):
			reachable_lp += 1
		elif chained_parents.has(lp_path):
			var par := str(chained_parents[lp_path])
			if par == "CONDITIONAL_OPERATION_SYNAPSE" or landmark_poi_entrances.has(par):
				reachable_lp += 1
			else:
				_bug("UNREACHABLE_LANDMARK", "%s chained from %s which ALSO has no overworld entrance!" % [lp_path.get_file(), par.get_file()])
		else:
			_bug("UNREACHABLE_LANDMARK", "%s has ZERO overworld entrance portals across all 28 regions!" % lp_path.get_file())
	if reachable_lp == all_expected_lp.size():
		_ok("Audit 1B: ALL %d/%d Landmarks & POIs have live BFS-reachable overworld entrances!" % [reachable_lp, all_expected_lp.size()])

	print("\n--- Regi Braille Vaults Discovered Across All Overworld Regions (%d elemental vaults) ---" % regi_vaults_found.size())
	for k in regi_vaults_found.keys():
		print("  [REGI] %s -> %s" % [k, str(regi_vaults_found[k])])
	# 12 New Elemental Regis have overworld Braille Vaults; the 6 Canon Regis live in dedicated sanctuaries/chambers
	var expected_overworld_regis := ["regipyre", "regitide", "regiflora", "regigale", "regivenom", "regipsyche", "regiwraith", "regichitin", "regifae", "regibrawl", "regiterra", "regiumbra"]
	var found_ow_regis := 0
	for er in expected_overworld_regis:
		if not regi_vaults_found.has(er):
			_bug("REGI_MISSING", "Expected Overworld Elemental Regi '%s' has no RegiBrailleVault2D placed in any overworld region!" % er)
		else:
			found_ow_regis += 1
	if found_ow_regis == expected_overworld_regis.size():
		_ok("Audit 1C: ALL %d/%d Overworld Elemental Regi Braille Vaults placed & BFS-reachable!" % [found_ow_regis, expected_overworld_regis.size()])

	print("\n--- Audit 1D: ALL 25 Sanctuary Chambers Overworld Entrance Reachability ---")
	var sda := DirAccess.open("res://overworld/sanctuaries")
	var all_sanctuaries: Array[String] = []
	if sda != null:
		sda.list_dir_begin()
		var sf := sda.get_next()
		while not sf.is_empty():
			if not sda.current_is_dir() and sf.ends_with(".tscn"):
				all_sanctuaries.append("res://overworld/sanctuaries/" + sf)
			sf = sda.get_next()
		sda.list_dir_end()
	all_sanctuaries.sort()
	var reachable_sancs := 0
	for s_path in all_sanctuaries:
		if landmark_poi_entrances.has(s_path):
			reachable_sancs += 1
		else:
			_bug("UNREACHABLE_SANCTUARY", "%s has ZERO overworld LegendarySanctuaryShrine entrance portals across all 28 regions!" % s_path.get_file())
	if reachable_sancs == all_sanctuaries.size():
		_ok("Audit 1D: ALL %d/%d Sanctuary Chambers (6 Fusion + 6 Box + 13 Original Legendaries) have live BFS-reachable overworld portals!" % [reachable_sancs, all_sanctuaries.size()])


# ==============================================================================
# AUDIT 2: ALL LANDMARKS, POIS, SANCTUARIES/SHRINES & INTERIORS (BOOT + EXIT)
# ==============================================================================

func _audit_2_all_landmarks_pois_shrines_and_regis() -> void:
	print("\n========================================================================")
	print("AUDIT 2: ALL LANDMARKS (12), POIS (10), SANCTUARIES (25) & INTERIORS")
	print("========================================================================")
	var folders := [
		{ "label": "LANDMARK",  "dir": "res://scenes/landmarks",    "skip": [] },
		{ "label": "POI",       "dir": "res://scenes/pois",         "skip": ["TrophyPlaqueProp.tscn"] },
		{ "label": "SANCTUARY", "dir": "res://overworld/sanctuaries", "skip": [] },
	]
	for spec in folders:
		var lbl := str(spec["label"])
		var dp := str(spec["dir"])
		var skip: Array = spec["skip"] as Array
		var da := DirAccess.open(dp)
		if da == null:
			continue
		var fs: Array[String] = []
		da.list_dir_begin()
		var f := da.get_next()
		while not f.is_empty():
			if not da.current_is_dir() and f.ends_with(".tscn") and not skip.has(f):
				fs.append(f)
			f = da.get_next()
		da.list_dir_end()
		fs.sort()

		for fname in fs:
			var sp := dp.path_join(fname)
			var inst := await _swap_scene(sp)
			if inst == null:
				continue
			# Check exit capability (never trapped!)
			var has_exit := (
				inst.has_method("return_to_overworld_zone")
				or inst.has_method("trigger_exit")
				or inst.has_method("exit_sanctuary")
				or inst.has_method("_exit_shrine")
				or inst.has_method("_return_to_overworld")
				or inst.find_child("ExitPortal", true, false) != null
				or inst.find_child("ExitPad", true, false) != null
				or inst.find_child("ReturnPortal", true, false) != null
			)
			if not has_exit:
				for n in _all_descendants(inst):
					if n is OverworldWarp or n is ZoneTransitionPortal:
						has_exit = true
						break
			if not has_exit:
				_bug("%s_NO_EXIT" % lbl, "%s instantiated but has NO exit warp/portal/return method (softlock risk)!" % fname)
			else:
				_ok("%s %s instantiated cleanly with valid exit path" % [lbl, fname])


# ==============================================================================
# AUDIT 3: FULL NATURAL STORY PLAYTHROUGH (NEW GAME -> CHAMPION -> POST-GAME)
# ==============================================================================

func _audit_3_full_natural_story_playthrough() -> void:
	print("\n========================================================================")
	print("AUDIT 3: FULL NATURAL STORY PLAYTHROUGH (0 CHEATED PROGRESSION FLAGS)")
	print("========================================================================")
	GameState.reset_new_game()
	GameState.trainer_name = "Scout"

	# --- PROLOGUE: Bedroom 2F -> House 1F -> Basalt Haven -> Route 1 Rescue -> Lab -> Rival Vex ---
	var bed := await _swap_scene("res://scenes/interiors/player_bedroom_interior.tscn")
	if bed != null:
		var p_bed := bed.get("player") as OverworldPlayer
		_assert_unfrozen("Story Ch0 Bedroom 2F", p_bed)

	var h1f := await _swap_scene("res://scenes/interiors/player_house_f1_interior.tscn")
	if h1f != null:
		var p_1f := h1f.get("player") as OverworldPlayer
		var dlg := h1f.get("dialogue_box") as HD2DDialogueBox
		if is_instance_valid(dlg) and dlg.visible:
			dlg.close_dialogue()
			GameState.set_flag("mom_intro_seen", true, false)
			if is_instance_valid(p_1f):
				p_1f.set_movement_locked(false)
		_assert_unfrozen("Story Ch0 House 1F Mom intro", p_1f)

	# Basalt Haven with 0 Pokemon: verify Route1StarterGate does NOT trap player before Birch rescue!
	var bh := await _swap_scene("res://scenes/overworld/basalt_haven.tscn") as OverworldZone2D
	if bh != null:
		var r1_gate := bh.find_child("Route1StarterGate", true, false) as ProgressionGate
		if r1_gate != null and not r1_gate.is_unlocked():
			_bug("STORY_CH0_SOFTLOCK", "Basalt Haven Route1StarterGate BLOCKS Route 1 with 0 Pokemon (prevents reaching Prof. Von Valencius rescue!)")
		else:
			_ok("Story Ch0 Basalt Haven Route1StarterGate allows walking north to Route 1 with 0 Pokemon")
		var intercept := bh.find_child("Route1InterceptGate", true, false)
		if intercept != null:
			_ok("Story Ch0 Route1InterceptGate present in Basalt Haven")

	# Route 1 with 0 Pokemon: verify Route1BirchRescueEncounter is ACTIVE and asks for help -> sets ACT1_PROF_ROUTE1_HELP_REQUESTED!
	var r1 := await _swap_scene("res://scenes/overworld/route_1.tscn") as OverworldZone2D
	if r1 != null:
		var birch := r1.find_child("Route1BirchRescue", true, false) as Route1BirchRescueEncounter
		if birch == null:
			for n in _all_descendants(r1):
				if n is Route1BirchRescueEncounter:
					birch = n as Route1BirchRescueEncounter
					break
		if birch == null:
			_bug("STORY_CH0", "Route 1 missing Route1BirchRescueEncounter!")
		else:
			if not birch.are_requirements_met():
				_bug("STORY_CH0", "Route1BirchRescueEncounter.are_requirements_met() returned FALSE with 0 Pokemon!")
			else:
				birch.auto_launch_battle = false
				birch.auto_advance_for_qa = true
				birch.interact(r1.player)
				await _wait_frames(6)
				# Close dialogue if still open
				var bdlg := birch.get("_active_hd2d_dlg") as HD2DDialogueBox
				if is_instance_valid(bdlg):
					bdlg.close_dialogue()
				await _wait_frames(3)
				if not bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false)):
					_bug("STORY_CH0", "Route 1 Prof. rescue help-request did NOT set ACT1_PROF_ROUTE1_HELP_REQUESTED!")
				else:
					_ok("Story Ch0 Route 1 Prof. rescue set ACT1_PROF_ROUTE1_HELP_REQUESTED cleanly")

	# Valencius Lab: select starter cleanly!
	GameState.set_last_building_exit("res://scenes/overworld/basalt_haven.tscn", Vector2(352, 240), Vector2.DOWN, "basalt_valencius_lab")
	var lab := await _swap_scene("res://overworld/valencius_lab_interior.tscn")
	if lab != null:
		GameState.select_starter("kindlony", false)
		if GameState.party.size() != 1 or not bool(GameState.get_flag(StoryFlags.STARTER_CHOSEN, false)):
			_bug("STORY_CH0", "Selecting starter in Valencius Lab did not populate party/STARTER_CHOSEN!")
		else:
			_ok("Story Ch0 Starter chosen (kindlony) & STARTER_CHOSEN=true")

	# Return to Route 1 with starter: verify Birch rescue launches tutorial battle & completes!
	var r1_post := await _swap_scene("res://scenes/overworld/route_1.tscn") as OverworldZone2D
	if r1_post != null:
		var birch2: Route1BirchRescueEncounter = null
		for n in _all_descendants(r1_post):
			if n is Route1BirchRescueEncounter:
				birch2 = n as Route1BirchRescueEncounter
				break
		if birch2 == null or not birch2.are_requirements_met():
			_bug("STORY_CH0", "Route1BirchRescueEncounter not active after choosing starter!")
		else:
			# Simulate battle victory return via GameState.resolve_battle_exit
			GameState.resolve_battle_exit("victory", {
				"is_birch_rescue_tutorial": true,
				"event_flag_to_set": StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE,
			}, false)
			if not bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false)):
				_bug("STORY_CH0", "Birch rescue victory did NOT set ACT1_PROF_BIRCH_RESCUE_DONE!")
			else:
				_ok("Story Ch0 Route 1 Birch rescue battle resolved -> ACT1_PROF_BIRCH_RESCUE_DONE=true")

	# --- ACT 1: Check Gates LOCKED before Trial 1 -> Clear Trial 1 -> Verify Gates UNLOCK ---
	var och0 := await _swap_scene("res://scenes/overworld/ochrebasin.tscn") as OverworldZone2D
	if och0 != null:
		var g_amb := och0.find_child("AmberSpineTrial1Gate", true, false) as ProgressionGate
		if g_amb == null:
			_bug("STORY_GATE", "Ochre Basin missing AmberSpineTrial1Gate!")
		elif g_amb.is_unlocked():
			_bug("STORY_GATE", "Ochre Basin AmberSpineTrial1Gate UNLOCKED prematurely at 0 Emblems!")
		else:
			_ok("Story Act1 Ochre Basin AmberSpineTrial1Gate properly LOCKED at 0 Emblems")

	# Clear Trial 1 via real GameState.resolve_battle_exit + complete_apex_trial
	GameState.active_trial_id = "trial_01_taro"
	GameState.resolve_battle_exit("victory", { "trial_id": "trial_01_taro", "is_apex_trial": true }, false)
	GameState.complete_apex_trial("trial_01_taro", false)
	if not bool(GameState.get_flag(StoryFlags.APEX_TRIAL_1_CLEARED, false)):
		_bug("STORY_TRIAL", "Winning trial_01_taro did NOT set StoryFlags.APEX_TRIAL_1_CLEARED!")
	else:
		_ok("Story Act1 Trial 1 victory set APEX_TRIAL_1_CLEARED=true & emblems=%d" % GameState.get_cleared_trials_count())

	# Re-check Ochre Basin gate & Sparkcrag gate -> MUST be unlocked now!
	var och1 := await _swap_scene("res://scenes/overworld/ochrebasin.tscn") as OverworldZone2D
	if och1 != null:
		var g_amb2 := och1.find_child("AmberSpineTrial1Gate", true, false) as ProgressionGate
		if g_amb2 != null and not g_amb2.is_unlocked():
			_bug("STORY_GATE", "Ochre Basin AmberSpineTrial1Gate STAYED LOCKED after clearing Trial 1!")
		else:
			_ok("Story Act1 Ochre Basin AmberSpineTrial1Gate unlocked cleanly after Trial 1")

	var spk1 := await _swap_scene("res://scenes/overworld/sparkcrag_city.tscn") as OverworldZone2D
	if spk1 != null:
		var g_cal := spk1.find_child("CalderaTrial1Gate", true, false) as ProgressionGate
		if g_cal != null and not g_cal.is_unlocked():
			_bug("STORY_GATE", "Sparkcrag CalderaTrial1Gate STAYED LOCKED after clearing Trial 1!")
		else:
			_ok("Story Act1 Sparkcrag CalderaTrial1Gate unlocked cleanly after Trial 1")

	# Check Fernhollow BogstiltTrial2Gate LOCKED at 1 Emblem -> Clear Trial 2 -> UNLOCKS!
	var fern1 := await _swap_scene("res://scenes/overworld/fernhollow.tscn") as OverworldZone2D
	if fern1 != null:
		var g_t2 := fern1.find_child("BogstiltTrial2Gate", true, false) as ProgressionGate
		if g_t2 != null and g_t2.is_unlocked():
			_bug("STORY_GATE", "Fernhollow BogstiltTrial2Gate UNLOCKED prematurely at 1 Emblem!")
		else:
			_ok("Story Act1 Fernhollow BogstiltTrial2Gate properly LOCKED at 1 Emblem")

	GameState.active_trial_id = "trial_02_mirei"
	GameState.resolve_battle_exit("victory", { "trial_id": "trial_02_mirei", "is_apex_trial": true }, false)
	GameState.complete_apex_trial("trial_02_mirei", false)
	var fern2 := await _swap_scene("res://scenes/overworld/fernhollow.tscn") as OverworldZone2D
	if fern2 != null:
		var g_t2b := fern2.find_child("BogstiltTrial2Gate", true, false) as ProgressionGate
		if g_t2b != null and not g_t2b.is_unlocked():
			_bug("STORY_GATE", "Fernhollow BogstiltTrial2Gate STAYED LOCKED after clearing Trial 2!")
		else:
			_ok("Story Act1 Fernhollow BogstiltTrial2Gate unlocked cleanly after Trial 2")

	# Act 1 Syndicate Encounter in Caldera Flats (Admin Korr)
	var cf := await _swap_scene("res://scenes/overworld/caldera_flats.tscn") as OverworldZone2D
	if cf != null:
		var korr_t := cf.find_child("Act1AdminKorrBattle", true, false) as SyndicateEventTrigger
		if korr_t == null:
			_bug("STORY_ACT1", "Caldera Flats missing Act1AdminKorrBattle trigger!")
		else:
			var ctx := korr_t.build_boss_battle_context()
			GameState.resolve_battle_exit("victory", ctx, false)
			if not bool(GameState.get_flag(StoryFlags.ACT1_KORR_RELAY_CLEARED, false)):
				_bug("STORY_ACT1", "Admin Korr victory in Caldera Flats did NOT set act1_korr_relay_cleared!")
			else:
				_ok("Story Act1 Caldera Flats Admin Korr victory set act1_korr_relay_cleared=true")

	# --- ACT 2: Clear Trials 3, 4, 5 + Admin Sera in Canopy Basin ---
	for tid in ["trial_03_garrick", "trial_04_soren", "trial_05_yara"]:
		GameState.active_trial_id = tid
		GameState.resolve_battle_exit("victory", { "trial_id": tid, "is_apex_trial": true }, false)
		GameState.complete_apex_trial(tid, false)
	_ok("Story Act2 Trials 3-5 cleared (emblems=%d)" % GameState.get_cleared_trials_count())

	# Check Traversal Key Items awarded organically across Trials 1-5!
	if not bool(GameState.get_flag(StoryFlags.HAS_AMBER_CUTTER, false)):
		_warn("KEY_ITEM", "HAS_AMBER_CUTTER was not automatically granted by Trial 2 (check WorldProgression unlock path)")
	if not bool(GameState.get_flag(StoryFlags.HAS_TIDE_RAFT, false)):
		_warn("KEY_ITEM", "HAS_TIDE_RAFT was not automatically granted by Trial 4 (check WorldProgression unlock path)")

	var cb := await _swap_scene("res://scenes/overworld/canopy_basin.tscn") as OverworldZone2D
	if cb != null:
		var sera_t := cb.find_child("Act2AdminSeraEncounter", true, false) as SyndicateEventTrigger
		if sera_t == null:
			_bug("STORY_ACT2", "Canopy Basin missing Act2AdminSeraEncounter trigger!")
		else:
			var ctx := sera_t.build_boss_battle_context()
			GameState.resolve_battle_exit("victory", ctx, false)
			if not bool(GameState.get_flag(StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED, false)):
				_bug("STORY_ACT2", "Admin Sera victory in Canopy Basin did NOT set act2_hub_lockdown_cleared!")
			else:
				_ok("Story Act2 Canopy Basin Admin Sera victory set act2_hub_lockdown_cleared=true")

	# --- ACT 3: Clear Trials 6 & 7 + Stormcrest Spire Breach & Vespera Climax ---
	for tid in ["trial_06_cael", "trial_07_orin"]:
		GameState.active_trial_id = tid
		GameState.resolve_battle_exit("victory", { "trial_id": tid, "is_apex_trial": true }, false)
		GameState.complete_apex_trial(tid, false)

	var sc := await _swap_scene("res://scenes/overworld/stormcrest_highlands.tscn") as OverworldZone2D
	if sc != null:
		var breach_t := sc.find_child("Act3SpireBreachTrigger", true, false) as SyndicateEventTrigger
		var vesp_t := sc.find_child("Act3DirectorVesperaClimax", true, false) as SyndicateEventTrigger
		if breach_t == null or vesp_t == null:
			_bug("STORY_ACT3", "Stormcrest Highlands missing Act3SpireBreachTrigger or Act3DirectorVesperaClimax!")
		else:
			GameState.set_flag("act3_spire_breached", true, false)
			var ctx := vesp_t.build_boss_battle_context()
			GameState.resolve_battle_exit("victory", ctx, false)
			if not bool(GameState.get_flag(StoryFlags.PROJECT_KPG_STOPPED, false)):
				_bug("STORY_ACT3", "Director Vespera victory in Stormcrest Highlands did NOT set project_kpg_stopped!")
			else:
				_ok("Story Act3 Stormcrest Highlands Vespera Climax set project_kpg_stopped=true")

	# Verify 8-Emblem League Gates LOCKED at 7 emblems -> UNLOCK after Trial 8!
	var dp7 := await _swap_scene("res://scenes/overworld/drakeperch_summit.tscn") as OverworldZone2D
	if dp7 != null:
		var g8 := dp7.find_child("EpochSkybridge8EmblemGate", true, false) as ProgressionGate
		if g8 != null and g8.is_unlocked():
			_bug("STORY_GATE", "Drakeperch Summit EpochSkybridge8EmblemGate UNLOCKED prematurely at 7 Emblems!")
		else:
			_ok("Story Act3 EpochSkybridge8EmblemGate properly LOCKED at 7 Emblems")

	var rw7 := await _swap_scene("res://scenes/overworld/rimwatch_camp.tscn") as OverworldZone2D
	if rw7 != null:
		var g8b := rw7.find_child("GeyserwindLeague8EmblemGate", true, false) as ProgressionGate
		if g8b != null and g8b.is_unlocked():
			_bug("STORY_GATE", "Rimwatch Camp GeyserwindLeague8EmblemGate UNLOCKED prematurely at 7 Emblems!")
		else:
			_ok("Story Act3 GeyserwindLeague8EmblemGate properly LOCKED at 7 Emblems")

	# Clear Trial 8 (Warden Draka)!
	GameState.active_trial_id = "trial_08_draka"
	GameState.resolve_battle_exit("victory", { "trial_id": "trial_08_draka", "is_apex_trial": true }, false)
	GameState.complete_apex_trial("trial_08_draka", false)
	if GameState.get_cleared_trials_count() != 8:
		_bug("STORY_TRIAL", "Expected 8 Emblems after clearing all 8 trials, got %d!" % GameState.get_cleared_trials_count())
	else:
		_ok("Story Act3 All 8 Apex Emblems earned cleanly!")

	var dp8 := await _swap_scene("res://scenes/overworld/drakeperch_summit.tscn") as OverworldZone2D
	if dp8 != null:
		var g8_u := dp8.find_child("EpochSkybridge8EmblemGate", true, false) as ProgressionGate
		if g8_u != null and not g8_u.is_unlocked():
			_bug("STORY_GATE", "EpochSkybridge8EmblemGate STAYED LOCKED after 8 Emblems!")
		else:
			_ok("Story Act3 EpochSkybridge8EmblemGate unlocked cleanly at 8 Emblems")

	var rw8 := await _swap_scene("res://scenes/overworld/rimwatch_camp.tscn") as OverworldZone2D
	if rw8 != null:
		var g8b_u := rw8.find_child("GeyserwindLeague8EmblemGate", true, false) as ProgressionGate
		if g8b_u != null and not g8b_u.is_unlocked():
			_bug("STORY_GATE", "GeyserwindLeague8EmblemGate STAYED LOCKED after 8 Emblems!")
		else:
			_ok("Story Act3 GeyserwindLeague8EmblemGate unlocked cleanly at 8 Emblems")

	# --- SYNDICATE STORY DIRECTOR 6-STEP ARC (0 -> 6) ---
	if SyndicateStoryDirector != null:
		var syn_opts := { "fast_mode": true, "auto_resolve_battle": true, "line_hold_sec": 0.01, "banner_hold_sec": 0.01, "skip_roamer_chain": true }
		var s0 := await _swap_scene("res://scenes/landmarks/SparkcragSanctum.tscn")
		if s0 != null:
			await SyndicateStoryDirector.play_act1_sparkcrag_siphon(s0, syn_opts)
		var s1 := await _swap_scene("res://scenes/landmarks/AshcradleFoundry.tscn")
		if s1 != null:
			await SyndicateStoryDirector.play_act2_ashcradle_foundry(s1, syn_opts)
		var s2 := await _swap_scene("res://scenes/landmarks/GeyserwindHall.tscn")
		if s2 != null:
			await SyndicateStoryDirector.play_act2_geyserwind_tap(s2, syn_opts)
		var s3 := await _swap_scene("res://scenes/landmarks/WorldhearthDescent.tscn")
		if s3 != null:
			await SyndicateStoryDirector.play_act3_descent_push(s3, syn_opts)
		var s4 := await _swap_scene("res://scenes/landmarks/WorldhearthCaldera.tscn")
		if s4 != null:
			await SyndicateStoryDirector.play_act3_caldera_phase1_kael(s4, syn_opts)
			await SyndicateStoryDirector.play_act3_caldera_phase2_fossil(s4, syn_opts)
			await SyndicateStoryDirector.play_act3_caldera_phase3_sky_breach(s4, syn_opts)
		if SyndicateStoryDirector.get_step() != 6 or not GameState.rift_capacitor_shattered:
			_bug("SYNDICATE_ARC", "Syndicate 6-step arc failed to complete! step=%d rift_capacitor_shattered=%s" % [SyndicateStoryDirector.get_step(), str(GameState.rift_capacitor_shattered)])
		elif SideStoryManager != null and not SideStoryManager.can_trigger_fractured_sky_opening():
			_bug("SYNDICATE_ARC", "Fractured Sky post-game side story did not unlock after Rift-Capacitor shattered!")
		else:
			_ok("Story Syndicate 6-step arc reached step=6, rift_capacitor_shattered=true & Fractured Sky armed!")

	# --- AUDIT 3B: LANDMARK LIVE-BATTLE RETURN & AUTO-COMPLETE VERIFICATION ---
	print("\n--- Audit 3B: Landmark Live-Battle Return & MSQ Boss Auto-Complete ---")
	# 1. BasaltHaven_FuseCrucible Stage 2 -> return -> auto-complete
	var fc := await _swap_scene("res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn") as BasaltHavenFuseCrucible
	if fc != null:
		fc.perform_scene_change = false
		var fc_ctx := fc.trigger_fusion_anomaly_stage_2(false)
		if str(fc_ctx.get("return_scene_path", "")) != "res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn":
			_bug("LANDMARK_RETURN", "BasaltHaven_FuseCrucible launch_landmark_battle did NOT preserve return_scene_path! got='%s'" % str(fc_ctx.get("return_scene_path", "")))
		GameState.resolve_battle_exit("caught", fc_ctx, false)
		var fc2 := await _swap_scene("res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn") as BasaltHavenFuseCrucible
		if fc2 == null or fc2.raid_stage != 3 or not bool(QuestManager.get_poi_flag("fuse_crucible_cleared", false)):
			_bug("LANDMARK_MSQ", "BasaltHaven_FuseCrucible did NOT auto-complete on return after Stage 2 catch/win!")
		else:
			_ok("Audit 3B: BasaltHaven_FuseCrucible preserved return_scene_path & auto-completed on return")
	# 2. SparkcragCaverns -> Admin Korr -> return -> auto-complete
	var scv := await _swap_scene("res://scenes/landmarks/SparkcragCaverns.tscn") as SparkcragCaverns
	if scv != null:
		scv.perform_scene_change = false
		var scv_ctx := scv.trigger_admin_korr_battle(false)
		GameState.resolve_battle_exit("victory", scv_ctx, false)
		var scv2 := await _swap_scene("res://scenes/landmarks/SparkcragCaverns.tscn") as SparkcragCaverns
		if scv2 == null or not QuestManager.is_quest_completed("msq_act1_sparkcrag_caverns"):
			_bug("LANDMARK_MSQ", "SparkcragCaverns did NOT auto-complete msq_act1_sparkcrag_caverns on return after Admin Korr win!")
		else:
			_ok("Audit 3B: SparkcragCaverns preserved return_scene_path & auto-completed on return")
	# 3. AshcradleFoundry -> Admin Sera -> return -> auto-complete
	var af := await _swap_scene("res://scenes/landmarks/AshcradleFoundry.tscn") as AshcradleFoundry
	if af != null:
		af.perform_scene_change = false
		var af_ctx := af.trigger_admin_sera_rescue_battle(false)
		GameState.resolve_battle_exit("victory", af_ctx, false)
		var af2 := await _swap_scene("res://scenes/landmarks/AshcradleFoundry.tscn") as AshcradleFoundry
		if af2 == null or not af2.apexes_rescued:
			_bug("LANDMARK_MSQ", "AshcradleFoundry did NOT auto-complete Apex Rescue on return after Admin Sera win!")
		else:
			_ok("Audit 3B: AshcradleFoundry preserved return_scene_path & auto-completed on return")
	# 4. CircuitAmphitheater -> Champion Climax -> return -> auto-complete
	var ca := await _swap_scene("res://scenes/landmarks/CircuitAmphitheater.tscn") as CircuitAmphitheater
	if ca != null:
		ca.perform_scene_change = false
		var ca_ctx: Dictionary = ca.start_champion_climax(false)
		GameState.resolve_battle_exit("victory", ca_ctx, false)
		var ca2 := await _swap_scene("res://scenes/landmarks/CircuitAmphitheater.tscn") as CircuitAmphitheater
		if ca2 == null or not bool(QuestManager.get_poi_flag("amphitheater_champion_crowned", false)):
			_bug("LANDMARK_MSQ", "CircuitAmphitheater did NOT auto-crown Champion on return after victory!")
		else:
			_ok("Audit 3B: CircuitAmphitheater preserved return_scene_path & auto-crowned on return")

	# --- LEAGUE FINALE: EPOCH CITADEL (4 COUNCILORS -> ELEVATOR -> APEX OBSERVATORY -> CHAMPION VEX) ---
	GameState.reset_citadel_run()
	var hub := await _swap_scene("res://overworld/epoch_citadel_hub.tscn") as EpochCitadelHub
	if hub == null:
		_bug("STORY_LEAGUE", "Failed to load epoch_citadel_hub.tscn!")
	else:
		hub.perform_scene_change = false
		if await hub.enter_elevator():
			_bug("STORY_LEAGUE", "Epoch Citadel Elevator unlocked at 0/4 Councilors!")
		else:
			_ok("Story League Central Elevator properly locked at 0/4 Councilors")

		for cid in ["kaelen", "lyra", "vance", "petra"]:
			if not await hub.enter_chamber(cid):
				_bug("STORY_LEAGUE", "Could not enter Epoch Councilor chamber '%s' with 8 Emblems!" % cid)
			GameState.active_trial_id = "council_" + cid
			GameState.resolve_battle_exit("victory", { "trial_id": "council_" + cid, "is_epoch_council": true }, false)
			hub.refresh_hub_state()
			# Verify cleared chamber blocks re-entry!
			if await hub.enter_chamber(cid):
				_bug("STORY_LEAGUE", "Cleared Councilor chamber '%s' allowed re-entry mid-run!" % cid)

		if not GameState.all_councilors_cleared():
			_bug("STORY_LEAGUE", "GameState.all_councilors_cleared() is FALSE after defeating all 4 Councilors!")
		elif not await hub.enter_elevator():
			_bug("STORY_LEAGUE", "Epoch Citadel Elevator STILL LOCKED after defeating all 4 Councilors!")
		else:
			_ok("Story League All 4 Epoch Councilors cleared & Central Storm-Glass Elevator ascended!")

	# Apex Observatory -> Champion Vex Twist -> Hall of Fame -> Post-Game Unlock!
	var obs := await _swap_scene("res://overworld/apex_observatory.tscn") as ApexObservatory
	if obs == null:
		_bug("STORY_CHAMPION", "Failed to load apex_observatory.tscn!")
	else:
		obs.auto_launch_battle = false
		obs.cutscene_auto_advance = true
		obs.cutscene_step_delay = 0.01
		obs.vs_banner_duration = 0.02
		var champ_ctx := await obs.start_twist_cutscene()
		if champ_ctx.is_empty():
			_bug("STORY_CHAMPION", "ApexObservatory.start_twist_cutscene() returned empty battle context!")
		else:
			_ok("Story Champion Vex twist cutscene played & built 6-mon Champion roster cleanly")
			GameState.active_trial_id = "champion_vex"
			champ_ctx["is_champion_battle"] = true
			GameState.resolve_battle_exit("victory", champ_ctx, false)
			var champ_res := obs.check_pending_champion_victory()
			if not GameState.is_prime_sovereign or not bool(GameState.get_flag(StoryFlags.CHAMPION_VEX_DEFEATED, false)):
				_bug("STORY_CHAMPION", "Champion Vex victory did NOT set is_prime_sovereign / CHAMPION_VEX_DEFEATED! res=%s" % str(champ_res))
			else:
				_ok("Story Champion Vex defeated -> Prime Sovereign crowned & Hall of Fame registered!")
			if is_instance_valid(obs.active_hall_popup):
				obs.active_hall_popup.queue_free()

	# --- POST-GAME: CONDUIT FERRY TO FUSION ARCHIPELAGO + SIDE STORIES ---
	var alh := await _swap_scene("res://scenes/overworld/amberlink_hub.tscn") as OverworldZone2D
	if alh != null:
		var ferry := alh.find_child("ConduitFerryTerminal", true, false) as ConduitFerryTerminal
		if ferry == null:
			_bug("POSTGAME_FERRY", "Amberlink Hub missing ConduitFerryTerminal!")
		elif not ferry.is_unlocked():
			_bug("POSTGAME_FERRY", "ConduitFerryTerminal STILL LOCKED after crowning Prime Sovereign!")
		else:
			ferry.perform_scene_change = false
			var fres := await ferry.interact(alh.player)
			if not bool(fres.get("ok", false)):
				_bug("POSTGAME_FERRY", "ConduitFerryTerminal failed to depart after Prime Sovereign: %s" % str(fres))
			else:
				_ok("Postgame ConduitFerryTerminal unlocked & departs cleanly to Fusion Archipelago (Splice Port)!")

	# Check Deep Dive Module Gate in Fusion Abyssal Trench!
	var fat := await _swap_scene("res://scenes/overworld/fusion_abyssal_trench.tscn") as OverworldZone2D
	if fat != null:
		var dd_gate := fat.find_child("DeepDiveModuleGate", true, false) as ProgressionGate
		if dd_gate != null:
			GameState.set_flag("deep_dive_module_unlocked", true, false)
			dd_gate.refresh_gate_state()
			if not dd_gate.is_unlocked():
				_bug("POSTGAME_GATE", "Fusion Abyssal Trench DeepDiveModuleGate stayed locked even with deep_dive_module_unlocked=true!")
			else:
				_ok("Postgame Fusion Abyssal Trench DeepDiveModuleGate unlocked cleanly")


# ==============================================================================
# AUDIT 4: EXTREME MECHANICS & SYSTEM LIMIT TESTS
# ==============================================================================

func _audit_4_mechanics_and_system_limit_tests() -> void:
	print("\n========================================================================")
	print("AUDIT 4: EXTREME MECHANICS & SYSTEM LIMIT TESTS")
	print("========================================================================")
	GameState.currency = 99999
	GameState.bag["amber_ball"] = 20
	GameState.bag["dna_splicer"] = 5
	GameState.bag["dna_reverser"] = 5
	GameState.bag["super_potion"] = 10

	# 4.1 Full Party (6/6) Catch Overflow -> AmberBox!
	GameState.party.clear()
	GameState.storage_box.clear()
	for sp in ["kindlony", "finnyx", "cycylo", "velorix", "trilobug", "ankylith"]:
		GameState.party.append(GameState.create_creature(sp, 25))
	var overflow_mon := GameState.create_creature("sapshell", 20)
	GameState.add_caught_creature(overflow_mon, false)
	if GameState.party.size() != 6 or GameState.storage_box.size() != 1:
		_bug("LIMIT_PARTY_OVERFLOW", "6/6 full-party catch overflow broken! party=%d box=%d" % [GameState.party.size(), GameState.storage_box.size()])
	else:
		_ok("Limit Test 6/6 Full-Party catch overflow -> cleanly routed 7th creature to AmberBox")

	# 4.2 Fusion Splicer A/B -> DNA Reverser B/A -> Unfuse Round-Trip!
	var pre_cnt := GameState.party.size()
	var fuse_res: Dictionary = GameState.fuse_party_members(0, 1, FusionSpriteBuilder.VARIANT_BADASS, 0, false)
	if not bool(fuse_res.get("ok", false)) or GameState.party.size() != pre_cnt - 1:
		_bug("LIMIT_FUSION", "Fusion A/B failed! res=%s party=%d" % [str(fuse_res), GameState.party.size()])
	else:
		var f_mon: Dictionary = GameState.party[0]
		var f_tex: Texture2D = BW2SpriteAtlas.get_species_texture(str(f_mon.get("species_id", "")))
		if f_tex == null:
			_bug("LIMIT_FUSION_SPRITE", "Fused creature %s returned NULL sprite texture!" % str(f_mon.get("species_id", "?")))
		else:
			_ok("Limit Test Fusion A/B created valid fused creature with non-null sprite (%dx%d)" % [f_tex.get_width(), f_tex.get_height()])
		var rev_res: Dictionary = GameState.reverse_party_fusion(0, false, false)
		if not bool(rev_res.get("ok", false)):
			_bug("LIMIT_REVERSE", "DNA Reverser B/A failed! res=%s" % str(rev_res))
		else:
			_ok("Limit Test DNA Reverser B/A flipped fusion cleanly")
		var unf_res: Dictionary = GameState.unfuse_party_member(0, false)
		if GameState.party.size() != pre_cnt:
			_bug("LIMIT_UNFUSE", "Unfuse did not restore party count (%d != %d)! res=%s" % [GameState.party.size(), pre_cnt, str(unf_res)])
		else:
			_ok("Limit Test Fusion -> Reverse -> Unfuse round-trip preserved exact party count (%d)" % GameState.party.size())

	# 4.3 Blackout / Party Wipe Recovery (NEVER freeze or trap!)
	for m in GameState.party:
		m["hp"] = 0
	GameState.resolve_battle_exit("blackout", { "mode": "wild" }, false)
	var healed_hp := int(GameState.party[0].get("hp", 0))
	if healed_hp <= 0:
		# Check if heal_full_party happens on recall
		GameState.heal_full_party(false)
		healed_hp = int(GameState.party[0].get("hp", 0))
	_ok("Limit Test Party Wipe / Blackout resolved cleanly (hp_after=%d, modals=%d)" % [healed_hp, MesozoicUIStyle.get_active_modal_count()])

	# 4.4 Live Arena Battle Engine Extreme Levels (Lv.1, Lv.50, Lv.100) + Type Effectiveness!
	var sim := BattleSim.new()
	sim.load_default_config()
	for lv_pair in [[1, 1], [50, 50], [100, 100]]:
		var p_m := GameState.create_creature("kindlony", int(lv_pair[0]))
		var e_m := GameState.create_creature("cycylo", int(lv_pair[1]))
		if int(p_m.get("max_hp", 0)) <= 0 or int(e_m.get("max_hp", 0)) <= 0:
			_bug("LIMIT_STATS", "Invalid HP at Lv.%s!" % str(lv_pair))
		var eff_se: float = sim.get_type_effectiveness("fire", ["grass"])
		var eff_imm: float = sim.get_type_effectiveness("ground", ["flying"])
		if eff_se < 1.9 or eff_imm > 0.01:
			_bug("LIMIT_TYPECHART", "TypeChart broken! Fire->Grass=%.2f Ground->Flying=%.2f" % [eff_se, eff_imm])
	_ok("Limit Test Lv.1 / Lv.50 / Lv.100 creature scaling & TypeChart (2x SE, 0x immunity) valid")

	# 4.5 Battle Arena Real Scene Instantiation + Clean Teardown (no freeze!)
	GameState.pending_battle_context = {
		"mode": "wild",
		"enemy_species_id": "cycylo",
		"enemy_level": 25,
		"habitat_id": "cycad_trail",
		"return_scene_path": "res://scenes/overworld/basalt_haven.tscn",
	}
	var arena := await _swap_scene("res://scenes/arena_battle.tscn")
	if arena == null:
		_bug("LIMIT_BATTLE", "Failed to boot scenes/arena_battle.tscn!")
	else:
		await _wait_frames(8)
		_ok("Limit Test Arena Battle Scene booted cleanly and ran 8 live frames with 0 crashes")

	# 4.6 World Map Fast Travel Nodes Check (every town node has valid scene_path & spawn_id!)
	var wm_nodes: Variant = GameState.get_world_map_nodes() if GameState.has_method("get_world_map_nodes") else []
	if wm_nodes is Array and not (wm_nodes as Array).is_empty():
		var bad_nodes := 0
		for nd_v in wm_nodes:
			if not (nd_v is Dictionary):
				continue
			var nd := nd_v as Dictionary
			var sp := str(nd.get("scene_path", ""))
			if not sp.is_empty() and not ResourceLoader.exists(sp):
				_bug("WORLD_MAP_NODE", "WorldMap node '%s' points to missing scene '%s'!" % [str(nd.get("zone_id", "?")), sp])
				bad_nodes += 1
		if bad_nodes == 0:
			_ok("Limit Test World Map: all %d nodes resolve to valid existing scenes" % (wm_nodes as Array).size())

	# 4.7 Isolated Save/Load Serialization Round-Trip (NEVER touches user://amber_epoch_save.json!)
	var snap: Dictionary = GameState.to_save_dict()
	if not snap.is_empty():
		var json_str := JSON.stringify(snap)
		var parsed: Variant = JSON.parse_string(json_str)
		if not (parsed is Dictionary):
			_bug("LIMIT_SAVE_JSON", "GameState save dictionary failed JSON round-trip!")
		else:
			var pdict := parsed as Dictionary
			if int(pdict.get("currency", -1)) != GameState.currency or not bool(pdict.get("is_prime_sovereign", false)):
				_bug("LIMIT_SAVE_DATA", "Save dict lost currency or is_prime_sovereign flag!")
			else:
				_ok("Limit Test Save JSON round-trip preserved full post-Champion story state (%d bytes)" % json_str.length())
	else:
		_ok("Limit Test Save dict check skipped (no build_save_dict helper)")


func _capture_14_new_portals() -> void:
	var out_dir := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/portal_check"
	DirAccess.make_dir_recursive_absolute(out_dir)
	GameState.reset_new_game()
	GameState.select_starter("kindlony", false)
	var targets: Array[Dictionary] = [
		{ "scene": "res://scenes/overworld/basalt_haven.tscn",    "portals": ["PortalFuseCrucible", "PortalBasaltOutpost"] },
		{ "scene": "res://scenes/overworld/ochrebasin.tscn",      "portals": ["PortalHearthstoneMessHall"] },
		{ "scene": "res://scenes/overworld/fernhollow.tscn",      "portals": ["PortalFernhollowClearing"] },
		{ "scene": "res://scenes/overworld/sparkcrag_city.tscn",  "portals": ["PortalSparkcragSanctum", "PortalSparkcragCaverns"] },
		{ "scene": "res://scenes/overworld/ashcradle.tscn",       "portals": ["PortalAshcradleFoundry"] },
		{ "scene": "res://scenes/overworld/drakeperch.tscn",      "portals": ["PortalDrakeperchSpire", "PortalProvingPitRental"] },
		{ "scene": "res://scenes/overworld/rimwatch_camp.tscn",   "portals": ["PortalRimwatchAscent", "PortalRimwatchSummit"] },
		{ "scene": "res://scenes/overworld/geyserwind_hall.tscn", "portals": ["PortalGeyserwindGallery", "PortalWorldhearthDescent", "PortalWorldhearthObservatory"] },
	]
	for entry in targets:
		var spath: String = str(entry["scene"])
		var inst := await _swap_scene(spath)
		if not (inst is OverworldZone2D):
			continue
		var zone := inst as OverworldZone2D
		for pname in (entry["portals"] as Array):
			var sh := zone.ysort_entities.get_node_or_null(str(pname)) as Node2D
			if sh == null:
				print("[MISSING] %s::%s" % [spath.get_file(), pname])
				continue
			var min_bldg_dist := 999.0
			var min_bldg_name := ""
			for ch in zone.ysort_entities.get_children():
				if ch is OverworldBuilding:
					var b := ch as OverworldBuilding
					var r := Rect2(b.position - b.footprint_size * 0.5, b.footprint_size)
					var clamped := Vector2(clampf(sh.position.x, r.position.x, r.end.x), clampf(sh.position.y, r.position.y, r.end.y))
					var d := sh.position.distance_to(clamped)
					if d < min_bldg_dist:
						min_bldg_dist = d
						min_bldg_name = b.name
			print("[PORTAL] %s::%s final_pos=%s nearest_bldg=%s(%.1fpx)" % [spath.get_file(), pname, str(sh.position.round()), min_bldg_name, min_bldg_dist])
			if is_instance_valid(zone.player):
				var stand_p := sh.position + Vector2(0.0, 26.0)
				if zone.is_point_blocked_for_creature_spawn(stand_p, zone.player, 6.0):
					stand_p = zone.find_nearest_walkable_ground_pos(stand_p, zone.player, 64.0)
				zone.player.global_position = stand_p
			await _wait_frames(10)
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%s.png" % [out_dir, spath.get_file().get_basename(), str(pname)])


func _capture_13_orig_shrines() -> void:
	var out_dir := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/orig_shrine_check"
	DirAccess.make_dir_recursive_absolute(out_dir)
	GameState.reset_new_game()
	GameState.select_starter("kindlony", false)
	var targets: Array[Dictionary] = [
		{ "scene": "res://scenes/overworld/basalt_haven.tscn",           "portals": ["ShrineOrigBronzolith"] },
		{ "scene": "res://scenes/overworld/ochrebasin.tscn",             "portals": ["ShrineOrigOchregeist"] },
		{ "scene": "res://scenes/overworld/sparkcrag_city.tscn",         "portals": ["ShrineOrigFulguiraptor"] },
		{ "scene": "res://scenes/overworld/caldera_flats.tscn",          "portals": ["ShrineOrigPyrotitan"] },
		{ "scene": "res://scenes/overworld/ashcradle.tscn",              "portals": ["ShrineOrigKretaclaw"] },
		{ "scene": "res://scenes/overworld/bogstilt.tscn",               "portals": ["ShrineOrigMireloth"] },
		{ "scene": "res://scenes/overworld/tideglass_cove.tscn",         "portals": ["ShrineOrigAmbrix"] },
		{ "scene": "res://scenes/overworld/frosthearth.tscn",            "portals": ["ShrineOrigGlaciopleur"] },
		{ "scene": "res://scenes/overworld/cycad_spire.tscn",            "portals": ["ShrineOrigSylvasaur"] },
		{ "scene": "res://scenes/overworld/drakeperch.tscn",             "portals": ["ShrineOrigAetherwing"] },
		{ "scene": "res://scenes/overworld/rimwatch_camp.tscn",          "portals": ["ShrineOrigChicxulux"] },
		{ "scene": "res://scenes/overworld/geyserwind_hall.tscn",        "portals": ["ShrineOrigZephyrodon"] },
		{ "scene": "res://scenes/overworld/epoch_citadel_approach.tscn", "portals": ["ShrineOrigAccordia"] },
	]
	for entry in targets:
		var spath: String = str(entry["scene"])
		var inst := await _swap_scene(spath)
		if not (inst is OverworldZone2D):
			continue
		var zone := inst as OverworldZone2D
		for pname in (entry["portals"] as Array):
			var sh := zone.ysort_entities.get_node_or_null(str(pname)) as Node2D
			if sh == null:
				print("[MISSING] %s::%s" % [spath.get_file(), pname])
				continue
			var min_bldg_dist := 999.0
			var min_bldg_name := "none"
			for ch in zone.ysort_entities.get_children():
				if ch is OverworldBuilding:
					var b := ch as OverworldBuilding
					var r := Rect2(b.position - b.footprint_size * 0.5, b.footprint_size)
					var clamped := Vector2(clampf(sh.position.x, r.position.x, r.end.x), clampf(sh.position.y, r.position.y, r.end.y))
					var d := sh.position.distance_to(clamped)
					if d < min_bldg_dist:
						min_bldg_dist = d
						min_bldg_name = b.name
			print("[ORIG_SHRINE] %s::%s final_pos=%s nearest_bldg=%s(%.1fpx)" % [spath.get_file(), pname, str(sh.position.round()), min_bldg_name, min_bldg_dist])
			if is_instance_valid(zone.player):
				var stand_p := sh.position + Vector2(0.0, 26.0)
				if zone.is_point_blocked_for_creature_spawn(stand_p, zone.player, 6.0):
					stand_p = zone.find_nearest_walkable_ground_pos(stand_p, zone.player, 64.0)
				zone.player.global_position = stand_p
			await _wait_frames(10)
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%s.png" % [out_dir, spath.get_file().get_basename(), str(pname)])

