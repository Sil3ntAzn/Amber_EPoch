extends Node

## Automated Boot Data & Scene Validator Autoload (res://autoload/boot_validator.gd).
## Dev-only singleton that runs once on _ready() when OS.is_debug_build() is true,
## auditing Species/Learnsets, Fossil & Grotto tables, Scene/Warp paths, and
## Apex Trial / Field Gear progression registries. Prints a color-coded summary.

signal validation_completed(report: Dictionary)

const CORE_SCENE_PATHS: Array[String] = [
	"res://scenes/overworld.tscn",
	"res://scenes/arena_battle.tscn",
	"res://scenes/interiors/player_bedroom_interior.tscn",
	"res://scenes/interiors/player_house_f1_interior.tscn",
	"res://overworld/valencius_lab_interior.tscn",
	"res://overworld/fossil_nursery_interior.tscn",
	"res://overworld/amber_arcade_interior.tscn",
	"res://overworld/amber_preserve_lobby.tscn",
	"res://overworld/amber_preserve_dome.tscn",
	"res://overworld/hidden_grotto_interior.tscn",
	"res://overworld/epoch_citadel_hub.tscn",
	"res://overworld/apex_observatory.tscn",
	"res://overworld/sanctuaries/sanctuary_glacier_vault.tscn",
	"res://overworld/sanctuaries/sanctuary_umbra_crypt.tscn",
	"res://overworld/sanctuaries/sanctuary_helix_atoll.tscn",
	"res://overworld/sanctuaries/sanctuary_caldera_arch.tscn",
	"res://overworld/sanctuaries/sanctuary_abyssal_trench.tscn",
	"res://overworld/sanctuaries/sanctuary_distortion_spire.tscn",
]

const QA_BOT_SCRIPT_PATH: String = "res://tools/qa_playthrough_bot.gd"

var last_report: Dictionary = {}
var _qa_overlay: Node = null


func _ready() -> void:
	if not OS.is_debug_build():
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run_validation", true)


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_F11:
			get_viewport().set_input_as_handled()
			toggle_qa_overlay()


func toggle_qa_overlay() -> Node:
	if not OS.is_debug_build():
		return null
	if not is_instance_valid(_qa_overlay):
		if not ResourceLoader.exists(QA_BOT_SCRIPT_PATH):
			return null
		var bot_script := ResourceLoader.load(QA_BOT_SCRIPT_PATH) as GDScript
		if bot_script == null:
			return null
		_qa_overlay = bot_script.new() as Node
		if _qa_overlay == null:
			return null
		_qa_overlay.set("auto_run_and_quit", false)
		add_child(_qa_overlay)
	if _qa_overlay.has_method("toggle_overlay"):
		_qa_overlay.call("toggle_overlay")
	return _qa_overlay


func run_validation(print_output: bool = true) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var checks_run: int = 0

	checks_run += _audit_species_and_learnsets(errors, warnings)
	checks_run += _audit_scene_and_warp_paths(errors, warnings)
	checks_run += _audit_progression_and_gear(errors, warnings)

	var report: Dictionary = {
		"passed": errors.is_empty(),
		"error_count": errors.size(),
		"warning_count": warnings.size(),
		"checks_run": checks_run,
		"errors": errors.duplicate(),
		"warnings": warnings.duplicate(),
	}
	last_report = report

	if print_output:
		_print_report(report)

	validation_completed.emit(report.duplicate(true))
	return report


func _audit_species_and_learnsets(errors: Array[String], warnings: Array[String]) -> int:
	var checks: int = 0
	var species_db: Dictionary = GameState.SPECIES_BASE_DATA

	# 1. SPECIES_LEARNSETS species & moves
	for raw_sp in GameState.SPECIES_LEARNSETS.keys():
		var sp_id := str(raw_sp).strip_edges().to_lower()
		checks += 1
		if not species_db.has(sp_id):
			errors.append("[ERROR] SPECIES_LEARNSETS unknown species_id '%s'" % sp_id)
		var entries: Variant = GameState.SPECIES_LEARNSETS[raw_sp]
		if not (entries is Array) or (entries as Array).is_empty():
			errors.append("[ERROR] SPECIES_LEARNSETS has empty move list for '%s'" % sp_id)
			continue
		for entry in (entries as Array):
			if entry is Dictionary:
				var mv_id := str((entry as Dictionary).get("move_id", "")).strip_edges().to_lower()
				checks += 1
				if mv_id.is_empty() or not MoveDatabase.has_move(mv_id):
					errors.append("[ERROR] SPECIES_LEARNSETS['%s'] references invalid move_id '%s'" % [sp_id, mv_id])

	# Reverse check: every species in SPECIES_BASE_DATA should have a learnset
	for raw_sp in species_db.keys():
		var sp_id := str(raw_sp).strip_edges().to_lower()
		checks += 1
		if not GameState.SPECIES_LEARNSETS.has(sp_id):
			warnings.append("[WARN] SPECIES_BASE_DATA species '%s' is missing from SPECIES_LEARNSETS" % sp_id)

	# 2. FOSSIL_CATALOG species
	for raw_fid in GameState.FOSSIL_CATALOG.keys():
		var f_meta: Dictionary = GameState.FOSSIL_CATALOG[raw_fid] as Dictionary
		var sp_id := str(f_meta.get("species_id", "")).strip_edges().to_lower()
		checks += 1
		if sp_id.is_empty() or not species_db.has(sp_id):
			errors.append("[ERROR] FOSSIL_CATALOG['%s'] references unknown species_id '%s'" % [str(raw_fid), sp_id])

	# 3. HIDDEN_GROTTO_TABLES rare creatures & bonus moves
	for raw_gid in GameState.HIDDEN_GROTTO_TABLES.keys():
		var g_table: Dictionary = GameState.HIDDEN_GROTTO_TABLES[raw_gid] as Dictionary
		var pool: Variant = g_table.get("rare_creatures", [])
		if not (pool is Array) or (pool as Array).is_empty():
			errors.append("[ERROR] HIDDEN_GROTTO_TABLES['%s'] has empty rare_creatures pool" % str(raw_gid))
			continue
		for raw_c in (pool as Array):
			if raw_c is Dictionary:
				var cd := raw_c as Dictionary
				var sp_id := str(cd.get("species_id", "")).strip_edges().to_lower()
				checks += 1
				if not species_db.has(sp_id):
					errors.append("[ERROR] HIDDEN_GROTTO_TABLES['%s'] unknown species_id '%s'" % [str(raw_gid), sp_id])
				var bonus_mv := str(cd.get("bonus_egg_or_tutor_move", "")).strip_edges().to_lower()
				if not bonus_mv.is_empty():
					checks += 1
					if not MoveDatabase.has_move(bonus_mv):
						errors.append("[ERROR] HIDDEN_GROTTO_TABLES['%s'] unknown bonus move '%s'" % [str(raw_gid), bonus_mv])

	# 4. TM_CATALOG moves
	for raw_tm in GameState.TM_CATALOG.keys():
		var tm_meta: Dictionary = GameState.TM_CATALOG[raw_tm] as Dictionary
		var mv_id := str(tm_meta.get("move_id", "")).strip_edges().to_lower()
		checks += 1
		if not MoveDatabase.has_move(mv_id):
			errors.append("[ERROR] TM_CATALOG['%s'] references invalid move_id '%s'" % [str(raw_tm), mv_id])

	# 5. Ported National/Fusion Dex JSON (species_db.json) & Fusion Archipelago Habitats (habitats.json)
	PortedDexLoader.ensure_loaded()
	for raw_psp in GameState.ported_species_db.keys():
		var p_id := str(raw_psp)
		var p_meta: Dictionary = GameState.ported_species_db[p_id] as Dictionary
		var p_learnset: Array = p_meta.get("learnset", []) as Array
		checks += 1
		if p_learnset.is_empty():
			errors.append("[ERROR] ported_species_db['%s'] has empty learnset" % p_id)
		for entry in p_learnset:
			if entry is Dictionary:
				var mv_id := str((entry as Dictionary).get("move_id", "")).strip_edges().to_lower()
				checks += 1
				if not MoveDatabase.has_move(mv_id):
					errors.append("[ERROR] ported_species_db['%s'] learnset references invalid move_id '%s'" % [p_id, mv_id])
		for raw_egg in (p_meta.get("egg_moves", []) as Array):
			var em_id := str(raw_egg).strip_edges().to_lower()
			if not em_id.is_empty():
				checks += 1
				if not MoveDatabase.has_move(em_id):
					errors.append("[ERROR] ported_species_db['%s'] egg_moves references invalid move_id '%s'" % [p_id, em_id])

	PostgameEncounterManager.ensure_loaded()
	for hz_id in PostgameEncounterManager.get_all_fusion_habitat_ids():
		var htab := PostgameEncounterManager.get_habitat_table(hz_id)
		for raw_p in (htab.get("pool", []) as Array):
			if raw_p is Dictionary:
				var sp_id := str((raw_p as Dictionary).get("species_id", "")).strip_edges().to_lower()
				checks += 1
				if not GameState.has_species(sp_id):
					errors.append("[ERROR] habitats.json['%s'] references unknown species_id '%s'" % [hz_id, sp_id])

	# 6. Standard & Hidden Abilities across Original + Ported Species vs AbilityManager
	for raw_sp in GameState.SPECIES_STANDARD_ABILITIES.keys():
		for raw_ab in (GameState.SPECIES_STANDARD_ABILITIES[raw_sp] as Array):
			var ab_id := str(raw_ab).strip_edges().to_lower()
			checks += 1
			if not AbilityManager.has_ability_def(ab_id):
				errors.append("[ERROR] SPECIES_STANDARD_ABILITIES['%s'] unknown ability '%s'" % [str(raw_sp), ab_id])
	for raw_sp in GameState.SPECIES_HIDDEN_ABILITIES.keys():
		var hab_id := str(GameState.SPECIES_HIDDEN_ABILITIES[raw_sp]).strip_edges().to_lower()
		checks += 1
		if not AbilityManager.has_ability_def(hab_id):
			errors.append("[ERROR] SPECIES_HIDDEN_ABILITIES['%s'] unknown ability '%s'" % [str(raw_sp), hab_id])
	for raw_psp in GameState.ported_species_db.keys():
		var p_meta: Dictionary = GameState.ported_species_db[raw_psp] as Dictionary
		for raw_ab in (p_meta.get("abilities", []) as Array):
			var ab_id := str(raw_ab).strip_edges().to_lower()
			if not ab_id.is_empty():
				checks += 1
				if not AbilityManager.has_ability_def(ab_id):
					errors.append("[ERROR] ported_species_db['%s'] unknown ability '%s'" % [str(raw_psp), ab_id])
		var p_hab := str(p_meta.get("hidden_ability", "")).strip_edges().to_lower()
		if not p_hab.is_empty():
			checks += 1
			if not AbilityManager.has_ability_def(p_hab):
				errors.append("[ERROR] ported_species_db['%s'] unknown hidden_ability '%s'" % [str(raw_psp), p_hab])

	# 7. Deep-Core Expedition Rental Blueprints & Legendary Targets (species, abilities, moves)
	for bp in ExpeditionManager.RENTAL_BLUEPRINTS:
		var sp_id := str(bp.get("species_id", "")).strip_edges().to_lower()
		checks += 1
		if not GameState.has_species(sp_id):
			errors.append("[ERROR] ExpeditionManager.RENTAL_BLUEPRINTS unknown species_id '%s'" % sp_id)
		var ab_id := str(bp.get("ability", "")).strip_edges().to_lower()
		checks += 1
		if not AbilityManager.has_ability_def(ab_id):
			errors.append("[ERROR] ExpeditionManager.RENTAL_BLUEPRINTS['%s'] unknown ability '%s'" % [sp_id, ab_id])
		for raw_mv in (bp.get("moves", []) as Array):
			var mv_id := str(raw_mv).strip_edges().to_lower()
			checks += 1
			if not MoveDatabase.has_move(mv_id):
				errors.append("[ERROR] ExpeditionManager.RENTAL_BLUEPRINTS['%s'] unknown move '%s'" % [sp_id, mv_id])
	for target_entry in ExpeditionManager.LEGENDARY_TARGETS:
		var sp_id := str(target_entry.get("species_id", "")).strip_edges().to_lower()
		checks += 1
		if not GameState.has_species(sp_id):
			errors.append("[ERROR] ExpeditionManager.LEGENDARY_TARGETS unknown species_id '%s'" % sp_id)
		var ab_id := str(target_entry.get("ability", "")).strip_edges().to_lower()
		checks += 1
		if not AbilityManager.has_ability_def(ab_id):
			errors.append("[ERROR] ExpeditionManager.LEGENDARY_TARGETS['%s'] unknown ability '%s'" % [sp_id, ab_id])
		for raw_mv in (target_entry.get("moves", []) as Array):
			var mv_id := str(raw_mv).strip_edges().to_lower()
			checks += 1
			if not MoveDatabase.has_move(mv_id):
				errors.append("[ERROR] ExpeditionManager.LEGENDARY_TARGETS['%s'] unknown move '%s'" % [sp_id, mv_id])

	# 8. ShopPopup Catalog vs GameState Bag Catalogs (no unviewable shop items)
	for cat_name in ShopPopup.SHOP_CATALOG.keys():
		for entry in (ShopPopup.SHOP_CATALOG[cat_name] as Array):
			if not (entry is Dictionary):
				continue
			var item_id := str((entry as Dictionary).get("id", "")).strip_edges().to_lower()
			checks += 1
			var recognized := (
				GameState.RECOVERY_ITEMS.has(item_id)
				or GameState.CATCH_ORBS_CATALOG.has(item_id)
				or GameState.HELD_RELIC_CATALOG.has(item_id)
				or GameState.VITAMINS.has(item_id)
				or GameState.EV_BERRIES.has(item_id)
				or GameState.TM_CATALOG.has(item_id)
				or GameState.EVOLUTION_RELICS.has(item_id)
				or GameState.FOSSIL_CATALOG.has(item_id)
				or item_id in ["ability_capsule", "ability_patch"]
				or item_id.ends_with("_mint")
			)
			if not recognized:
				errors.append("[ERROR] ShopPopup.SHOP_CATALOG['%s'] sells item '%s' missing from GameState Bag catalogs" % [str(cat_name), item_id])

	# 9. TriCoreRegistry Mesozoic trios & PortedDexLoader triple manifest sanity
	for trio in TriCoreRegistry.REGISTERED_TRIOS:
		if bool(trio.get("is_mesozoic", false)):
			for raw_sp in (trio.get("species", []) as Array):
				var sp_id := str(raw_sp).strip_edges().to_lower()
				checks += 1
				if not GameState.has_species(sp_id):
					errors.append("[ERROR] TriCoreRegistry Mesozoic trio '%s' references unknown species_id '%s'" % [str(trio.get("trio_id", "?")), sp_id])

	return checks


func _audit_scene_and_warp_paths(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	var zone_meta_cache: Dictionary = {}

	# 1. WORLD_MAP_NODES scene_path existence, non-legacy 2D TileMapLayer check & fast-travel Marker2D check
	for node in GameState.WORLD_MAP_NODES:
		var zid := str(node.get("zone_id", "unknown"))
		var spath := str(node.get("scene_path", "")).strip_edges()
		var ft_spawn := str(node.get("fast_travel_spawn_id", "")).strip_edges()
		checks += 1
		if spath.is_empty() or not ResourceLoader.exists(spath):
			errors.append("[ERROR] WORLD_MAP_NODES['%s'] missing scene_path '%s'" % [zid, spath])
			continue
		checks += 1
		if spath == "res://scenes/overworld.tscn" or spath == "res://scenes/fernhollow_camp.tscn":
			errors.append("[ERROR] WORLD_MAP_NODES['%s'] still points to legacy sandbox '%s'" % [zid, spath])
			continue

		var info := _inspect_overworld_scene(spath, zone_meta_cache)
		checks += 1
		if not bool(info.get("ok", false)):
			errors.append("[ERROR] WORLD_MAP_NODES['%s'] failed to instantiate '%s'" % [zid, spath])
			continue
		checks += 1
		if not bool(info.get("has_tilemap_layers", false)):
			errors.append("[ERROR] WORLD_MAP_NODES['%s'] ('%s') missing GroundLayer/DetailLayer/RoofCanopyLayer/YSortEntities" % [zid, spath])
		if not ft_spawn.is_empty():
			var spawns: Dictionary = info.get("spawns", {}) as Dictionary
			checks += 1
			if not spawns.has(ft_spawn.to_lower()):
				errors.append("[ERROR] WORLD_MAP_NODES['%s'] missing fast_travel_spawn_id Marker2D '%s' in '%s'" % [zid, ft_spawn, spath])

	# 1b. Cross-zone OverworldWarp, OverworldBuilding & ConduitFerryTerminal validation
	for src_path in zone_meta_cache.keys():
		var info: Dictionary = zone_meta_cache[src_path] as Dictionary
		for w_dict in (info.get("warps", []) as Array):
			var wd := w_dict as Dictionary
			var tgt_scene := str(wd.get("target_scene", "")).strip_edges()
			var tgt_spawn := str(wd.get("target_spawn", "")).strip_edges()
			checks += 1
			if tgt_scene.is_empty() or not ResourceLoader.exists(tgt_scene):
				errors.append("[ERROR] OverworldWarp '%s' in '%s' targets missing scene '%s'" % [str(wd.get("name", "?")), str(src_path), tgt_scene])
				continue
			if not tgt_spawn.is_empty():
				var tgt_info := _inspect_overworld_scene(tgt_scene, zone_meta_cache)
				var tgt_spawns: Dictionary = tgt_info.get("spawns", {}) as Dictionary
				checks += 1
				if not tgt_spawns.has(tgt_spawn.to_lower()):
					errors.append("[ERROR] OverworldWarp '%s' in '%s' targets missing Marker2D '%s' in '%s'" % [str(wd.get("name", "?")), str(src_path), tgt_spawn, tgt_scene])

		for b_dict in (info.get("buildings", []) as Array):
			var bd := b_dict as Dictionary
			var int_scene := str(bd.get("interior_scene", "")).strip_edges()
			checks += 1
			if int_scene.is_empty() or not ResourceLoader.exists(int_scene):
				errors.append("[ERROR] OverworldBuilding '%s' in '%s' targets missing interior '%s'" % [str(bd.get("name", "?")), str(src_path), int_scene])

		for f_dict in (info.get("ferries", []) as Array):
			var fd := f_dict as Dictionary
			var f_scene := str(fd.get("dest_scene", "")).strip_edges()
			var f_spawn := str(fd.get("dest_spawn", "")).strip_edges()
			checks += 1
			if f_scene.is_empty() or not ResourceLoader.exists(f_scene):
				errors.append("[ERROR] ConduitFerryTerminal '%s' in '%s' targets missing scene '%s'" % [str(fd.get("name", "?")), str(src_path), f_scene])
				continue
			if not f_spawn.is_empty():
				var f_info := _inspect_overworld_scene(f_scene, zone_meta_cache)
				var f_spawns: Dictionary = f_info.get("spawns", {}) as Dictionary
				checks += 1
				if not f_spawns.has(f_spawn.to_lower()):
					errors.append("[ERROR] ConduitFerryTerminal '%s' in '%s' targets missing Marker2D '%s' in '%s'" % [str(fd.get("name", "?")), str(src_path), f_spawn, f_scene])

		for sh_dict in (info.get("shrines", []) as Array):
			var sd := sh_dict as Dictionary
			var sh_scene := str(sd.get("chamber_scene", "")).strip_edges()
			checks += 1
			if sh_scene.is_empty() or not ResourceLoader.exists(sh_scene):
				errors.append("[ERROR] LegendarySanctuaryShrine '%s' in '%s' targets missing chamber '%s'" % [str(sd.get("name", "?")), str(src_path), sh_scene])

	# 2. Default HiddenGrottoEntrance scene path & core game scenes
	var probe_grotto := HiddenGrottoEntrance.new()
	var default_grotto_scene := probe_grotto.grotto_scene_path
	probe_grotto.free()
	checks += 1
	if default_grotto_scene.is_empty() or not ResourceLoader.exists(default_grotto_scene):
		errors.append("[ERROR] HiddenGrottoEntrance default grotto_scene_path missing: '%s'" % default_grotto_scene)

	for core_path in CORE_SCENE_PATHS:
		checks += 1
		if not ResourceLoader.exists(core_path):
			errors.append("[ERROR] Core scene path missing on disk: '%s'" % core_path)

	# 3. Live HiddenGrottoEntrance nodes in scene tree (if any)
	if is_inside_tree() and get_tree() != null:
		for g_node in get_tree().get_nodes_in_group("hidden_grotto_entrances"):
			if g_node is HiddenGrottoEntrance:
				var g_path := (g_node as HiddenGrottoEntrance).grotto_scene_path
				checks += 1
				if g_path.is_empty() or not ResourceLoader.exists(g_path):
					errors.append("[ERROR] HiddenGrottoEntrance '%s' missing scene '%s'" % [g_node.name, g_path])

	return checks


func _inspect_overworld_scene(scene_path: String, cache: Dictionary) -> Dictionary:
	if cache.has(scene_path):
		return cache[scene_path] as Dictionary
	var ps := load(scene_path) as PackedScene
	if ps == null:
		var fail := { "ok": false }
		cache[scene_path] = fail
		return fail
	var inst := ps.instantiate()
	if inst == null:
		var fail2 := { "ok": false }
		cache[scene_path] = fail2
		return fail2

	var spawns: Dictionary = {}
	var warps: Array[Dictionary] = []
	var buildings: Array[Dictionary] = []
	var ferries: Array[Dictionary] = []
	var shrines: Array[Dictionary] = []
	_collect_scene_audit_nodes(inst, spawns, warps, buildings, ferries, shrines)

	var has_layers := (
		inst.get_node_or_null("GroundLayer") is TileMapLayer
		and inst.get_node_or_null("DetailLayer") is TileMapLayer
		and inst.get_node_or_null("RoofCanopyLayer") is TileMapLayer
		and inst.get_node_or_null("YSortEntities") is Node2D
		and inst.get_node_or_null("OverworldAtmosphere") is OverworldAtmosphere
		and inst.get_node_or_null("SpawnMarkers") is Node2D
	)
	inst.free()

	var result := {
		"ok": true,
		"has_tilemap_layers": has_layers,
		"spawns": spawns,
		"warps": warps,
		"buildings": buildings,
		"ferries": ferries,
		"shrines": shrines,
	}
	cache[scene_path] = result
	return result


func _collect_scene_audit_nodes(
	node: Node,
	spawns: Dictionary,
	warps: Array[Dictionary],
	buildings: Array[Dictionary],
	ferries: Array[Dictionary],
	shrines: Array[Dictionary]
) -> void:
	if node is Marker2D:
		spawns[node.name.to_lower()] = true
		if node.has_meta("spawn_id"):
			spawns[str(node.get_meta("spawn_id")).strip_edges().to_lower()] = true
	elif node is OverworldWarp:
		var ow := node as OverworldWarp
		warps.append({
			"name": ow.name,
			"target_scene": ow.target_scene_path,
			"target_spawn": ow.target_spawn_id,
		})
	elif node is OverworldBuilding:
		var ob := node as OverworldBuilding
		buildings.append({
			"name": ob.name,
			"interior_scene": ob.interior_scene_path,
		})
	elif node is ConduitFerryTerminal:
		var cf := node as ConduitFerryTerminal
		ferries.append({
			"name": cf.name,
			"dest_scene": cf.destination_scene_path,
			"dest_spawn": cf.destination_spawn_id,
		})
	elif node is LegendarySanctuaryShrine:
		var sh := node as LegendarySanctuaryShrine
		shrines.append({
			"name": sh.name,
			"chamber_scene": sh.chamber_scene_path,
		})
	for child in node.get_children():
		_collect_scene_audit_nodes(child, spawns, warps, buildings, ferries, shrines)


func _audit_progression_and_gear(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	var species_db: Dictionary = GameState.SPECIES_BASE_DATA
	var valid_hazards: Array[String] = ArenaEnvironment.VALID_HAZARD_PRESETS
	var canonical_trial_ids: Array[String] = []

	checks += 1
	if GameState.APEX_TRIALS.size() != 8:
		errors.append("[ERROR] APEX_TRIALS expected 8 trials, found %d" % GameState.APEX_TRIALS.size())

	var prev_cap: int = GameState.BASE_LEVEL_CAP
	for entry in GameState.APEX_TRIALS:
		var tid := str(entry.get("trial_id", "")).strip_edges().to_lower()
		canonical_trial_ids.append(tid)

		# Valid hazard preset
		var hz := str(entry.get("hazard_preset_id", "")).strip_edges()
		checks += 1
		if not valid_hazards.has(hz):
			errors.append("[ERROR] APEX_TRIALS['%s'] invalid hazard_preset_id '%s'" % [tid, hz])

		# Strictly ascending level cap
		var cap_after: int = int(entry.get("level_cap_after", 0))
		checks += 1
		if cap_after <= prev_cap:
			errors.append("[ERROR] APEX_TRIALS['%s'] non-ascending level_cap_after (%d <= %d)" % [tid, cap_after, prev_cap])
		prev_cap = cap_after

		# Non-empty Warden roster & valid species IDs (check trial "roster" or BattleDojo.WARDEN_ROSTER_SPECIES)
		var roster: Variant = entry.get("roster", BattleDojo.WARDEN_ROSTER_SPECIES.get(tid, []))
		checks += 1
		if not (roster is Array) or (roster as Array).is_empty():
			errors.append("[ERROR] APEX_TRIALS['%s'] has empty Warden roster" % tid)
		else:
			for raw_sp in (roster as Array):
				var sp_id := str(raw_sp).strip_edges().to_lower()
				checks += 1
				if not species_db.has(sp_id):
					errors.append("[ERROR] APEX_TRIALS['%s'] roster contains unknown species_id '%s'" % [tid, sp_id])

	# Verify every FIELD_GEAR_CATALOG unlock maps to a valid canonical Apex Trial ID
	for raw_gid in GameState.FIELD_GEAR_CATALOG.keys():
		var g_meta: Dictionary = GameState.FIELD_GEAR_CATALOG[raw_gid] as Dictionary
		var unlock_tid := str(g_meta.get("unlock_trial_id", "")).strip_edges().to_lower()
		checks += 1
		if not canonical_trial_ids.has(unlock_tid):
			errors.append("[ERROR] FIELD_GEAR_CATALOG['%s'] maps to unknown unlock_trial_id '%s'" % [str(raw_gid), unlock_tid])

	return checks


func validate_external_entries(
	test_species_ids: Array[String],
	test_move_ids: Array[String],
	test_scene_paths: Array[String]
) -> Dictionary:
	var errors: Array[String] = []
	for sp in test_species_ids:
		if not GameState.has_species(sp.strip_edges().to_lower()):
			errors.append("[ERROR] Invalid species_id '%s'" % sp)
	for mv in test_move_ids:
		if not MoveDatabase.has_move(mv.strip_edges().to_lower()):
			errors.append("[ERROR] Invalid move_id '%s'" % mv)
	for p in test_scene_paths:
		if not ResourceLoader.exists(p.strip_edges()):
			errors.append("[ERROR] Missing scene_path '%s'" % p)
	return { "passed": errors.is_empty(), "errors": errors }


func _print_report(report: Dictionary) -> void:
	var errs: Array = report.get("errors", []) as Array
	var warns: Array = report.get("warnings", []) as Array
	var checks: int = int(report.get("checks_run", 0))

	if errs.is_empty():
		print_rich("[color=lime][BOOT VALIDATOR] PASSED (0 errors, %d checks)[/color]" % checks)
	else:
		print_rich("[color=red][BOOT VALIDATOR] FAILED (%d errors, %d warnings, %d checks)[/color]" % [errs.size(), warns.size(), checks])
		for e in errs:
			print_rich("[color=red]  %s[/color]" % str(e))

	for w in warns:
		print_rich("[color=yellow]  %s[/color]" % str(w))
