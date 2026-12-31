extends Node

## Comprehensive Headless Verification Suite for v1.6.0 Iconic Pokemon Cities,
## Matching HD-2D Interiors (12 Architectures, 43 Residence/Landmark Profiles, 12 Med-Bays,
## 9 Tech-Marts), Living City NPCs, 6 New Iconic Buildings + 4 3D POIs & Story Harmony!
## (res://tools/verify_iconic_cities_and_interiors.gd)

var _passed: int = 0
var _failed: int = 0

const VALID_HD2D_THEMES: Array[String] = [
	"trainer_home", "fossil_researcher", "fisherman_cottage", "botanist_cottage",
	"cartographer_studio", "hearth_bakery", "metropolis_office_tower", "obsidian_foundry_smithy",
	"maritime_museum_hall", "nordic_longhouse", "canopy_treehouse", "dragon_citadel_keep",
]


func _ready() -> void:
	call_deferred("_detach_and_run")


func _detach_and_run() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var root := tree.root
	if tree.current_scene == self:
		var placeholder := Node.new()
		placeholder.name = "DisposableStartScene"
		root.add_child(placeholder)
		tree.current_scene = placeholder
	elif get_parent() != root:
		reparent(root)
	await _run_all()


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _audit_town(spec: Dictionary) -> void:
	var label := str(spec["name"])
	var ok: bool = await ZoneManager.transition_to_zone(str(spec["scene"]), str(spec["spawn"]), Vector2.DOWN, str(spec["hab"]))
	_assert(ok, "Transition -> %s" % label)
	var zone := get_tree().current_scene as OverworldZone2D
	_assert(zone != null, "%s loaded as OverworldZone2D" % label)
	if zone == null:
		return
	for _i in range(4):
		await get_tree().process_frame

	# 1. Count enterable buildings & verify ZERO existing buildings removed + new POIs mounted
	var buildings: Array[OverworldBuilding] = []
	for ch in zone.ysort_entities.get_children():
		if ch is OverworldBuilding:
			buildings.append(ch as OverworldBuilding)
	var min_b := int(spec["min_buildings"])
	_assert(
		buildings.size() >= min_b,
		"%s preserves all buildings & new POIs" % label,
		"found=%d expected>=%d" % [buildings.size(), min_b]
	)

	# 2. Verify ZERO overlapping building footprints
	var b_overlaps: Array[String] = []
	for i in range(buildings.size()):
		var a := buildings[i]
		var ra := Rect2(a.position - a.footprint_size * 0.5, a.footprint_size).grow(-3.0)
		for j in range(i + 1, buildings.size()):
			var b := buildings[j]
			var rb := Rect2(b.position - b.footprint_size * 0.5, b.footprint_size).grow(-3.0)
			if ra.intersects(rb):
				b_overlaps.append("%s<->%s" % [a.name, b.name])
	_assert(b_overlaps.is_empty(), "%s zero overlapping building footprints" % label, ", ".join(b_overlaps))

	# 3. Verify EVERY building interior maps to a bespoke city profile (zero generic fallback!)
	var unmapped_profiles: Array[String] = []
	for b in buildings:
		var bid := b.building_id.strip_edges().to_lower()
		var ipath := b.interior_scene_path.strip_edges().to_lower()
		if ipath.ends_with("residence_workshop_interior.tscn"):
			if not BuildingInterior.RESIDENCE_PROFILES.has(bid):
				unmapped_profiles.append("RESIDENCE:%s(%s)" % [b.name, bid])
			else:
				var prof: Dictionary = BuildingInterior.RESIDENCE_PROFILES[bid]
				var th := str(prof.get("theme", ""))
				if not (th in VALID_HD2D_THEMES):
					unmapped_profiles.append("BAD_THEME:%s(%s)" % [bid, th])
		elif ipath.ends_with("med_bay_interior.tscn"):
			if not BuildingInterior.CITY_MEDBAY_PROFILES.has(bid):
				unmapped_profiles.append("MEDBAY:%s(%s)" % [b.name, bid])
		elif ipath.ends_with("tech_mart_interior.tscn"):
			if not BuildingInterior.CITY_TECHMART_PROFILES.has(bid):
				unmapped_profiles.append("TECHMART:%s(%s)" % [b.name, bid])
	_assert(unmapped_profiles.is_empty(), "%s 100%% bespoke city-matched interiors" % label, ", ".join(unmapped_profiles))

	# 4. Verify walkable player spawn & zero water-trapped or overlapping NPCs
	var spawn_ok := is_instance_valid(zone.player) and zone.is_tile_walkable_for_spawn(zone.player.global_position)
	_assert(spawn_ok, "%s player spawns on walkable ground" % label, str(zone.player.global_position if is_instance_valid(zone.player) else Vector2.ZERO))

	var npcs: Array[Node2D] = []
	for ch in zone.ysort_entities.get_children():
		if ch is DynamicLoreNPC and (ch as DynamicLoreNPC).prop_style == "npc":
			npcs.append(ch as Node2D)
	var min_npcs := int(spec.get("min_npcs", 2))
	_assert(npcs.size() >= min_npcs, "%s populated with living city NPCs" % label, "npcs=%d min=%d" % [npcs.size(), min_npcs])

	var npc_issues: Array[String] = []
	for i in range(npcs.size()):
		var a := npcs[i]
		if not zone.is_tile_walkable_for_spawn(a.position):
			npc_issues.append("%s@%s(non-walkable)" % [a.name, str(a.position)])
		for j in range(i + 1, npcs.size()):
			var b := npcs[j]
			var d := a.position.distance_to(b.position)
			if d < 10.0:
				npc_issues.append("%s<->%s(%.1fpx)" % [a.name, b.name, d])
	_assert(npc_issues.is_empty(), "%s zero trapped or overlapping NPCs" % label, ", ".join(npc_issues))


func _verify_interior_boot(scene_path: String, building_id: String, expected_title_substr: String) -> void:
	GameState.last_building_exit = {
		"zone_id": "verify_test",
		"scene_path": "res://scenes/overworld/basalt_haven.tscn",
		"building_id": building_id,
		"building_title": expected_title_substr,
		"return_position": Vector2(352.0, 288.0),
	}
	var ps := load(scene_path) as PackedScene
	_assert(ps != null, "Interior PackedScene loaded: %s (%s)" % [building_id, scene_path])
	if ps == null:
		return
	var inst := ps.instantiate()
	get_tree().root.add_child(inst)
	for _f in range(4):
		await get_tree().process_frame
	var title_ok := true
	if inst is BuildingInterior:
		var bi := inst as BuildingInterior
		var shown: String = str(bi._title_text).to_upper()
		title_ok = expected_title_substr.is_empty() or shown.contains(expected_title_substr.to_upper())
		_assert(title_ok, "Interior [%s] boots with matching title" % building_id, "shown='%s' expected~='%s'" % [shown.strip_edges(), expected_title_substr])
	else:
		_assert(inst != null, "Custom Interior [%s] instantiated cleanly" % building_id)
	inst.queue_free()
	await get_tree().process_frame


func _run_all() -> void:
	print("=== VERIFY v1.6.0 ICONIC POKEMON CITIES, INTERIORS, POIS & STORY ===")
	if GameState != null and GameState.party.is_empty():
		if GameState.has_method("give_starter"):
			GameState.call("give_starter", "kindlony")
		else:
			GameState.party.append({"species_id": "kindlony", "level": 25, "hp": 72, "max_hp": 72})

	# Part 1: Verify WorldProgression & Story Unification
	var wp_integ: Dictionary = WorldProgression.validate_integrity()
	_assert(bool(wp_integ.get("ok", false)), "WorldProgression.validate_integrity() passes", str(wp_integ.get("errors", [])))
	var af: Dictionary = WorldProgression.raw_data.get("antagonist_faction", {})
	_assert(
		str(af.get("display_name", "")) == "Preservation Society"
		and str(af.get("alias", "")) == "Preservation Society"
		and str(af.get("leader_id", "")) == "director_vespera"
		and str(af.get("regional_director", "")) == "director_kael",
		"Antagonist faction unified (Preservation Society / Preservation Society / March + Briggs)"
	)
	var bh_town: Dictionary = WorldProgression.get_town("basalt_haven")
	_assert(int(bh_town.get("order", 0)) == 1, "Basalt Haven is canonical Town #1 (Starter Town)")
	var r1: Dictionary = WorldProgression.get_route("route_1")
	_assert(str(r1.get("from_id", "")) == "basalt_haven" and str(r1.get("to_id", "")) == "ochrebasin", "Route 1 connects Basalt Haven -> Ochre Town")

	# Part 2: Audit ALL 14 Towns & Cities Live!
	var all_towns: Array[Dictionary] = [
		{ "name": "Basalt Haven",      "scene": "res://scenes/overworld/basalt_haven.tscn",       "spawn": "BasaltHavenSpawn",    "hab": "cycad_trail",     "min_buildings": 8,  "min_npcs": 5 },
		{ "name": "Ochre Town",       "scene": "res://scenes/overworld/ochrebasin.tscn",         "spawn": "OchrebasinSpawn",     "hab": "amber_marsh",     "min_buildings": 6,  "min_npcs": 5 },
		{ "name": "Fernhollow",        "scene": "res://scenes/overworld/fernhollow.tscn",         "spawn": "FernhollowSpawn",     "hab": "fernhollow_camp", "min_buildings": 7,  "min_npcs": 4 },
		{ "name": "Galvona City",    "scene": "res://scenes/overworld/sparkcrag_city.tscn",     "spawn": "SparkcragSpawn",      "hab": "amber_marsh",     "min_buildings": 10, "min_npcs": 8 },
		{ "name": "Central Station",     "scene": "res://scenes/overworld/amberlink_hub.tscn",      "spawn": "AmberlinkHubSpawn",   "hab": "sunlit_canopy",   "min_buildings": 7,  "min_npcs": 6 },
		{ "name": "Kilnwick",         "scene": "res://scenes/overworld/ashcradle.tscn",          "spawn": "AshcradleSpawn",      "hab": "basalt_caldera",  "min_buildings": 6,  "min_npcs": 5 },
		{ "name": "Bogstilt",          "scene": "res://scenes/overworld/bogstilt.tscn",           "spawn": "BogstiltSpawn",       "hab": "sunlit_canopy",   "min_buildings": 7,  "min_npcs": 4 },
		{ "name": "Whitecap Village",       "scene": "res://scenes/overworld/frosthearth.tscn",        "spawn": "FrosthearthSpawn",    "hab": "obsidian_peak",   "min_buildings": 7,  "min_npcs": 5 },
		{ "name": "Port Nautilus",    "scene": "res://scenes/overworld/tideglass_cove.tscn",     "spawn": "TideglassCoveSpawn",  "hab": "tidepool_coast",  "min_buildings": 7,  "min_npcs": 8 },
		{ "name": "Cycadia",       "scene": "res://scenes/overworld/cycad_spire.tscn",        "spawn": "CycadSpireSpawn",     "hab": "sunlit_canopy",   "min_buildings": 6,  "min_npcs": 6 },
		{ "name": "Pteros Peak",        "scene": "res://scenes/overworld/drakeperch.tscn",         "spawn": "DrakeperchSpawn",     "hab": "obsidian_peak",   "min_buildings": 7,  "min_npcs": 5 },
		{ "name": "Camp Cretacea",     "scene": "res://scenes/overworld/rimwatch_camp.tscn",      "spawn": "RimwatchCampSpawn",   "hab": "obsidian_peak",   "min_buildings": 5,  "min_npcs": 6 },
		{ "name": "Steamworks",   "scene": "res://scenes/overworld/geyserwind_hall.tscn",    "spawn": "GeyserwindHallSpawn", "hab": "obsidian_peak",   "min_buildings": 3,  "min_npcs": 4 },
		{ "name": "Splice Port",       "scene": "res://scenes/overworld/fusion_splice_port.tscn", "spawn": "SplicePortSpawn",     "hab": "splice_port",     "min_buildings": 5,  "min_npcs": 4 },
	]
	for t in all_towns:
		await _audit_town(t)

	# Part 3: Verify Starter Town Strict Contract Still Passes!
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh_inst := bh_ps.instantiate()
	get_tree().root.add_child(bh_inst)
	await get_tree().process_frame
	var bh_audit: Dictionary = WorldProgression.audit_starting_town_scene(bh_inst)
	_assert(bool(bh_audit.get("ok", false)), "Basalt Haven Starting Town strict contract passes", str(bh_audit))
	bh_inst.queue_free()
	await get_tree().process_frame

	# Part 4: Live-Boot Representative Showcase Interiors (All 6 New HD-2D Room Themes + 6 New Iconic POIs + City Med-Bay/Mart/HQ)
	await _verify_interior_boot("res://overworld/interiors/residence_workshop_interior.tscn", "amberlink_radio_tower", "RADIO TOWER")
	await _verify_interior_boot("res://overworld/interiors/residence_workshop_interior.tscn", "tideglass_paleo_fan_club", "FAN CLUB")
	await _verify_interior_boot("res://overworld/interiors/residence_workshop_interior.tscn", "ashcradle_herb_apothecary", "APOTHECARY")
	await _verify_interior_boot("res://overworld/interiors/residence_workshop_interior.tscn", "frosthearth_alpine_teahouse", "TEA")
	await _verify_interior_boot("res://overworld/interiors/residence_workshop_interior.tscn", "splice_ribbon_syndicate", "RIBBON SOCIETY")
	await _verify_interior_boot("res://overworld/interiors/residence_workshop_interior.tscn", "splice_battle_cafe", "BATTLE CAFE")
	await _verify_interior_boot("res://overworld/interiors/residence_workshop_interior.tscn", "fernhollow_player_house", "SCOUT LODGE")
	await _verify_interior_boot("res://overworld/interiors/residence_workshop_interior.tscn", "cycad_treehouse_west", "TREEHOUSE")
	await _verify_interior_boot("res://overworld/interiors/med_bay_interior.tscn", "ochrebasin_med_bay", "OCHRE TOWN")
	await _verify_interior_boot("res://overworld/interiors/tech_mart_interior.tscn", "sparkcrag_commerce_tower_se", "COMMERCE")
	await _verify_interior_boot("res://overworld/interiors/tech_mart_interior.tscn", "drakeperch_tech_mart", "PTEROS PEAK")
	await _verify_interior_boot("res://overworld/interiors/tech_mart_interior.tscn", "citadel_approach_tech_mart", "SKYBRIDGE")
	await _verify_interior_boot("res://scenes/interiors/ObsidianSyndicateHQ.tscn", "obsidian_syndicate_hq", "PRESERVATION SOCIETY")

	print("----------------------------------------------------------------------")
	print("ICONIC CITIES & INTERIORS VERIFICATION: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
