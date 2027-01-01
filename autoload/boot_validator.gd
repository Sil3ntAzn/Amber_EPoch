extends Node

## Automated Boot Data & Scene Validator Autoload (res://autoload/boot_validator.gd).
## Dev-only singleton that runs once on _ready() when OS.is_debug_build() is true,
## auditing Species/Learnsets, Fossil & Grotto tables, Scene/Warp paths, and
## Warden Trial / Field Gear progression registries. Prints a color-coded summary.

signal validation_completed(report: Dictionary)

const CORE_SCENE_PATHS: Array[String] = [
	"res://scenes/overworld.tscn",
	"res://scenes/arena_battle.tscn",
	"res://scenes/hd2d/HD2DMasterRig.tscn",
	"res://scenes/buildings/AmberCoreMedBayExterior.tscn",
	"res://scenes/buildings/ValenciusLabExterior.tscn",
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
	"res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn",
	"res://overworld/sanctuaries/shrine_frosthearth_kyurem.tscn",
	"res://overworld/sanctuaries/shrine_drakeperch_rayquaza.tscn",
	"res://overworld/sanctuaries/shrine_temporal_dialga.tscn",
	"res://overworld/sanctuaries/shrine_tideglass_kyogre.tscn",
	"res://ui/BossHeadHUD.tscn",
	"res://ui/FuseCrucibleUI.tscn",
	"res://ui/ChronoRiftUI.tscn",
]

const QA_BOT_SCRIPT_PATH: String = "res://tools/qa_playthrough_bot.gd"
const ORIGINAL_LEGENDARIES_AUDIT_PATH: String = "res://tools/original_legendaries_audit.gd"

var last_report: Dictionary = {}
var _errors: Array[String] = []
var _warnings: Array[String] = []
var _checks_run: int = 0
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


func _validate_core_registries() -> void:
	_checks_run += _audit_species_and_learnsets(_errors, _warnings)
	_checks_run += _audit_botany_and_honey_species(_errors, _warnings)
	_checks_run += _audit_wild_encounter_tables(_errors, _warnings)
	_checks_run += _audit_scene_and_warp_paths(_errors, _warnings)
	_checks_run += _audit_progression_and_gear(_errors, _warnings)
	_checks_run += _audit_overworld_tree_spacing(_errors, _warnings)
	_checks_run += _audit_world_progression_blueprint(_errors, _warnings)
	_checks_run += _audit_modular_buildings_and_rest_houses(_errors, _warnings)
	_checks_run += _audit_living_towns(_errors, _warnings)
	_checks_run += _audit_narrative_expansion_and_quests(_errors, _warnings)
	_checks_run += _audit_character_archetype_registry(_errors, _warnings)
	_checks_run += _audit_overworld_gags(_errors, _warnings)
	_checks_run += _audit_story_landmarks_and_pois(_errors, _warnings)
	_checks_run += _audit_superboss_dialogues_and_themes(_errors, _warnings)
	_checks_run += _audit_paleo_tech_and_wardens(_errors, _warnings)
	_checks_run += _audit_final_combat_endgame_and_qa(_errors, _warnings)
	_checks_run += _audit_content_vfx_and_icon_coverage(_errors, _warnings)
	_checks_run += _audit_triple_fusion_sprites(_errors, _warnings)
	_checks_run += _audit_triple_fusion_bosses(_errors, _warnings)
	_checks_run += _audit_if_sprite_pipeline(_errors, _warnings)
	_checks_run += _audit_roamer_cutscenes(_errors, _warnings)
	_checks_run += _audit_ultra_beasts_and_chrono_rift(_errors, _warnings)
	_checks_run += _audit_postgame_side_stories(_errors, _warnings)
	_checks_run += _audit_ancient_paradox(_errors, _warnings)
	_checks_run += _audit_exclusive_anomalies(_errors, _warnings)


func run_all_checks() -> bool:
	_errors.clear()
	_warnings.clear()
	_checks_run = 0
	_validate_core_registries()
	_validate_original_legendaries() # <-- Runs automatically on every boot
	_validate_shiny_palettes()
	_validate_overworld_transition_portals()
	return _errors.is_empty()


func run_validation(print_output: bool = true) -> Dictionary:
	var passed := run_all_checks()

	var report: Dictionary = {
		"passed": passed,
		"error_count": _errors.size(),
		"warning_count": _warnings.size(),
		"checks_run": _checks_run,
		"errors": _errors.duplicate(),
		"warnings": _warnings.duplicate(),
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
		if sp_id.is_empty() or GameState.get_species_data(sp_id).is_empty():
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
		var p_abs: Array = p_meta.get("abilities", []) as Array
		checks += 1
		if p_abs.is_empty():
			errors.append("[ERROR] ported_species_db['%s'] has empty standard abilities pool" % str(raw_psp))
		for raw_ab in p_abs:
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

	# 6b. Custom & Expansion Species Registries (Ambree, Tyranids, Otter Line, Chonk 2.0, Anomaly Overrides)
	for amb_sp in AmbreeEvolutionDB.get_all_species_ids():
		for amb_ab in AmbreeEvolutionDB.get_standard_abilities(amb_sp):
			checks += 1
			if not AbilityManager.has_ability_def(amb_ab):
				errors.append("[ERROR] AmbreeEvolutionDB['%s'] unknown ability '%s'" % [amb_sp, amb_ab])
		var amb_ha := AmbreeEvolutionDB.get_hidden_ability(amb_sp)
		if not amb_ha.is_empty():
			checks += 1
			if not AbilityManager.has_ability_def(amb_ha):
				errors.append("[ERROR] AmbreeEvolutionDB['%s'] unknown hidden_ability '%s'" % [amb_sp, amb_ha])
	for tyr_sp in TyranidSpeciesDB.get_all_species_ids():
		for tyr_ab in TyranidSpeciesDB.get_standard_abilities(tyr_sp):
			checks += 1
			if not AbilityManager.has_ability_def(tyr_ab):
				errors.append("[ERROR] TyranidSpeciesDB['%s'] unknown ability '%s'" % [tyr_sp, tyr_ab])
		var tyr_ha := TyranidSpeciesDB.get_hidden_ability(tyr_sp)
		if not tyr_ha.is_empty():
			checks += 1
			if not AbilityManager.has_ability_def(tyr_ha):
				errors.append("[ERROR] TyranidSpeciesDB['%s'] unknown hidden_ability '%s'" % [tyr_sp, tyr_ha])
	for ot_sp in OtterLineSpeciesDB.get_all_species_ids():
		for ot_ab in OtterLineSpeciesDB.get_standard_abilities(ot_sp):
			checks += 1
			if not AbilityManager.has_ability_def(ot_ab):
				errors.append("[ERROR] OtterLineSpeciesDB['%s'] unknown ability '%s'" % [ot_sp, ot_ab])
		var ot_ha := OtterLineSpeciesDB.get_hidden_ability(ot_sp)
		if not ot_ha.is_empty():
			checks += 1
			if not AbilityManager.has_ability_def(ot_ha):
				errors.append("[ERROR] OtterLineSpeciesDB['%s'] unknown hidden_ability '%s'" % [ot_sp, ot_ha])
	for er_sp in ElementalRegiDB.get_all_species_ids():
		for er_ab in ElementalRegiDB.get_standard_abilities(er_sp):
			checks += 1
			if not AbilityManager.has_ability_def(er_ab):
				errors.append("[ERROR] ElementalRegiDB['%s'] unknown ability '%s'" % [er_sp, er_ab])
		var er_ha := ElementalRegiDB.get_hidden_ability(er_sp)
		if not er_ha.is_empty():
			checks += 1
			if not AbilityManager.has_ability_def(er_ha):
				errors.append("[ERROR] ElementalRegiDB['%s'] unknown hidden_ability '%s'" % [er_sp, er_ha])
		for er_mv in ElementalRegiDB.get_learnset(er_sp):
			if er_mv is Dictionary:
				var mv_id := str((er_mv as Dictionary).get("move_id", "")).strip_edges().to_lower()
				checks += 1
				if not MoveDatabase.has_move(mv_id):
					errors.append("[ERROR] ElementalRegiDB['%s'] learnset invalid move '%s'" % [er_sp, mv_id])
	for ch_ab in ChonkSpeciesDB.get_standard_abilities():
		checks += 1
		if not AbilityManager.has_ability_def(ch_ab):
			errors.append("[ERROR] ChonkSpeciesDB unknown ability '%s'" % ch_ab)
	var ch_ha := ChonkSpeciesDB.get_hidden_ability()
	if not ch_ha.is_empty():
		checks += 1
		if not AbilityManager.has_ability_def(ch_ha):
			errors.append("[ERROR] ChonkSpeciesDB unknown hidden_ability '%s'" % ch_ha)
	for anom_v in AnomalyVariantDB.ALL_VARIANTS:
		var a_ov := AnomalyVariantDB.get_ability_override(anom_v)
		if not a_ov.is_empty():
			checks += 1
			if not AbilityManager.has_ability_def(a_ov):
				errors.append("[ERROR] AnomalyVariantDB['%s'] unknown ability_override '%s'" % [anom_v, a_ov])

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
				or GameState.FIELD_HUNTING_ITEMS.has(item_id)
				or item_id in ["ability_capsule", "ability_patch", "dna_splicer", "amber_splicer", "prime_splicer", "helix_reverser", "amber_reverser", "dna_reverser"]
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
				if not species_db.has(sp_id) and GameState.get_species_data(sp_id).is_empty():
					errors.append("[ERROR] APEX_TRIALS['%s'] roster contains unknown species_id '%s'" % [tid, sp_id])

	# Verify every FIELD_GEAR_CATALOG unlock maps to a valid canonical Warden Trial ID
	for raw_gid in GameState.FIELD_GEAR_CATALOG.keys():
		var g_meta: Dictionary = GameState.FIELD_GEAR_CATALOG[raw_gid] as Dictionary
		var unlock_tid := str(g_meta.get("unlock_trial_id", "")).strip_edges().to_lower()
		checks += 1
		if not canonical_trial_ids.has(unlock_tid):
			errors.append("[ERROR] FIELD_GEAR_CATALOG['%s'] maps to unknown unlock_trial_id '%s'" % [str(raw_gid), unlock_tid])

	return checks


func _audit_botany_and_honey_species(errors: Array[String], _warnings: Array[String]) -> int:
	## Audits all 6 Foraging/Botany items AND all 5 Honey-Tree Exclusive Mesozoic species
	## (exact BSTs, moves, abilities, 96x96 cutout PNGs, and playable .wav cries on SFX_CRY!).
	var checks: int = 0
	for item_id in ["amber_gourd_pail", "sweet_amber_honey", "spiced_honey_bait", "rich_volcanic_mulch", "amber_nectar", "fossilized_sap_chunk"]:
		checks += 1
		var in_bot: bool = GameState.BOTANY_ITEMS.has(item_id)
		var in_rec: bool = GameState.RECOVERY_ITEMS.has(item_id)
		if not in_bot and not in_rec:
			errors.append("[ERROR] Missing registered foraging item '%s' in GameState" % item_id)

	var expected_honey_bsts: Dictionary = {
		"amberglow": 465,
		"nectaraptor": 490,
		"resinmaw": 505,
		"cycadwing": 495,
		"gildodon": 540,
	}
	for sp_id in expected_honey_bsts.keys():
		var sid := str(sp_id)
		var req_bst := int(expected_honey_bsts[sid])
		checks += 1
		if not GameState.SPECIES_BASE_DATA.has(sid):
			errors.append("[ERROR] Honey-Tree species '%s' missing from SPECIES_BASE_DATA" % sid)
			continue
		var sp_meta: Dictionary = GameState.SPECIES_BASE_DATA[sid] as Dictionary
		var bs: Dictionary = sp_meta.get("base_stats", {}) as Dictionary
		var bst: int = int(bs.get("hp", 0)) + int(bs.get("atk", 0)) + int(bs.get("def", 0)) + int(bs.get("sp_atk", 0)) + int(bs.get("sp_def", 0)) + int(bs.get("spd", 0))
		checks += 1
		if bst != req_bst:
			errors.append("[ERROR] Honey-Tree species '%s' BST=%d (expected %d)" % [sid, bst, req_bst])

		# Cutout sprite PNG check
		var cutout_path := "res://assets/sprites/cutouts/%s.png" % sid
		checks += 1
		if not ResourceLoader.exists(cutout_path):
			errors.append("[ERROR] Honey-Tree species '%s' missing 96x96 cutout '%s'" % [sid, cutout_path])

		# Playable .ogg/.wav cry on SFX_CRY check
		var cry_ogg := "res://assets/audio/cries/%s.ogg" % sid
		var cry_wav := "res://assets/audio/cries/%s.wav" % sid
		checks += 1
		if not ResourceLoader.exists(cry_ogg) and not ResourceLoader.exists(cry_wav):
			errors.append("[ERROR] Honey-Tree species '%s' missing playable cry '%s'" % [sid, cry_ogg])
		elif AudioManager != null:
			checks += 1
			if not AudioManager.has_playable_cry(sid):
				errors.append("[ERROR] AudioManager did not load playable cry for '%s'" % sid)
			checks += 1
			if AudioServer.get_bus_index("SFX_CRY") < 0:
				errors.append("[ERROR] Missing SFX_CRY audio bus for '%s'" % sid)

	for tex_p in [
		"res://assets/props/medbay_amber_crest_sign.png",
		"res://assets/props/medbay_amber_crest_emissive.png",
		"res://assets/props/medbay_sliding_glass_panel.png",
		"res://assets/props/medbay_warm_window.png",
		"res://assets/props/medbay_cycad_fern.png",
		"res://assets/props/lab_solar_panel_array.png",
		"res://assets/props/lab_sliding_glass_door.png",
		"res://assets/props/lab_sliding_glass_door_right.png",
		"res://assets/props/lab_observation_window.png",
		"res://assets/props/lab_greenhouse_glass.png",
		"res://assets/props/lab_conservatory_flora.png",
		"res://assets/props/lab_amber_crest_plaque.png",
	]:
		checks += 1
		if not ResourceLoader.exists(tex_p):
			errors.append("[ERROR] Missing Landmark Building texture '%s'" % tex_p)

	# Day/Night Cycle Autoload & Nocturnal Encounter Table Species Audit
	checks += 1
	if TimeOfDayManager == null:
		errors.append("[ERROR] TimeOfDayManager autoload missing!")
	for z_k in HabitatEncounterTables.NOCTURNAL_HABITAT_POOLS.keys():
		for n_raw in (HabitatEncounterTables.NOCTURNAL_HABITAT_POOLS[z_k] as Array):
			var sp_id := str((n_raw as Dictionary).get("species_id", "")).strip_edges().to_lower()
			checks += 1
			if not GameState.has_species(sp_id):
				errors.append("[ERROR] Nocturnal habitat pool '%s' references unknown species '%s'" % [str(z_k), sp_id])
	for r_k in HabitatEncounterTables.NOCTURNAL_FISHING_POOLS.keys():
		for f_raw in (HabitatEncounterTables.NOCTURNAL_FISHING_POOLS[r_k] as Array):
			var sp_id := str((f_raw as Dictionary).get("species_id", "")).strip_edges().to_lower()
			checks += 1
			if not GameState.has_species(sp_id):
				errors.append("[ERROR] Nocturnal fishing pool '%s' references unknown species '%s'" % [str(r_k), sp_id])

	# Dynamic HD-2D WeatherManager Autoload, Presets & Climate Tables Audit
	checks += 1
	if WeatherManager == null:
		errors.append("[ERROR] WeatherManager autoload missing!")
	else:
		for w_id in WeatherManager.VALID_WEATHERS:
			checks += 1
			if not WeatherManager.WEATHER_PROFILES.has(w_id):
				errors.append("[ERROR] WeatherManager missing WEATHER_PROFILES entry for '%s'" % w_id)
		for clim_k in WeatherManager.CLIMATE_TABLES.keys():
			var clim_arr: Array = WeatherManager.CLIMATE_TABLES[clim_k] as Array
			checks += 1
			if clim_arr.is_empty():
				errors.append("[ERROR] WeatherManager.CLIMATE_TABLES['%s'] is empty" % str(clim_k))
			for w_entry in clim_arr:
				var w_name := str((w_entry as Dictionary).get("weather", "")).strip_edges().to_lower()
				checks += 1
				if not WeatherManager.VALID_WEATHERS.has(w_name):
					errors.append("[ERROR] WeatherManager.CLIMATE_TABLES['%s'] unknown weather '%s'" % [str(clim_k), w_name])

	# 3 Weather-Exclusive Held Relics & 3 Weather-Exclusive Mesozoic Species (exact BSTs, 96x96 cutouts, playable .wav cries on SFX_CRY)
	for rel_id in ["charred_relic", "damp_amber_shard", "conductive_core"]:
		checks += 1
		if not RelicManager.has_relic_def(rel_id) or not GameState.HELD_RELIC_CATALOG.has(rel_id):
			errors.append("[ERROR] Weather held relic '%s' missing from RelicManager or HELD_RELIC_CATALOG" % rel_id)

	var expected_weather_bsts: Dictionary = {
		"ashenmaw":  520,
		"monsoodon": 535,
		"fulgurops": 545,
	}
	for w_sid in expected_weather_bsts.keys():
		var req_w_bst := int(expected_weather_bsts[w_sid])
		checks += 1
		if not GameState.SPECIES_BASE_DATA.has(w_sid):
			errors.append("[ERROR] Weather-exclusive species '%s' missing from SPECIES_BASE_DATA" % w_sid)
			continue
		var w_meta: Dictionary = GameState.SPECIES_BASE_DATA[w_sid] as Dictionary
		var w_bs: Dictionary = w_meta.get("base_stats", {}) as Dictionary
		var w_bst: int = int(w_bs.get("hp", 0)) + int(w_bs.get("atk", 0)) + int(w_bs.get("def", 0)) + int(w_bs.get("sp_atk", 0)) + int(w_bs.get("sp_def", 0)) + int(w_bs.get("spd", 0))
		checks += 1
		if w_bst != req_w_bst:
			errors.append("[ERROR] Weather-exclusive species '%s' BST=%d (expected %d)" % [w_sid, w_bst, req_w_bst])
		var w_cutout := "res://assets/sprites/cutouts/%s.png" % w_sid
		checks += 1
		if not ResourceLoader.exists(w_cutout):
			errors.append("[ERROR] Weather-exclusive species '%s' missing 96x96 cutout '%s'" % [w_sid, w_cutout])
		var w_cry_ogg := "res://assets/audio/cries/%s.ogg" % w_sid
		var w_cry_wav := "res://assets/audio/cries/%s.wav" % w_sid
		checks += 1
		if not ResourceLoader.exists(w_cry_ogg) and not ResourceLoader.exists(w_cry_wav):
			errors.append("[ERROR] Weather-exclusive species '%s' missing playable cry '%s'" % [w_sid, w_cry_ogg])
		elif AudioManager != null:
			checks += 1
			if not AudioManager.has_playable_cry(w_sid):
				errors.append("[ERROR] AudioManager did not load playable cry for '%s'" % w_sid)
			checks += 1
			if AudioServer.get_bus_index("SFX_CRY") < 0:
				errors.append("[ERROR] Missing SFX_CRY audio bus for '%s'" % w_sid)

	for wk in HabitatEncounterTables.WEATHER_EXCLUSIVE_ENCOUNTERS.keys():
		var w_entry: Dictionary = HabitatEncounterTables.WEATHER_EXCLUSIVE_ENCOUNTERS[wk] as Dictionary
		var wsp := str(w_entry.get("species_id", "")).strip_edges().to_lower()
		checks += 1
		if not GameState.has_species(wsp):
			errors.append("[ERROR] WEATHER_EXCLUSIVE_ENCOUNTERS['%s'] references unknown species '%s'" % [str(wk), wsp])

	# 2F Amber-Core Med-Bay Lounge, SummaryScreen QoL & Kindle Guild MissionManager audit
	checks += 1
	if not ResourceLoader.exists("res://overworld/interiors/medbay_2f.tscn"):
		errors.append("[ERROR] Missing 2F Med-Bay Lounge scene 'res://overworld/interiors/medbay_2f.tscn'")
	checks += 1
	if not ResourceLoader.exists("res://ui/summary_screen.gd"):
		errors.append("[ERROR] Missing SummaryScreen script 'res://ui/summary_screen.gd'")
	for ui_path in ["res://ui/pause_menu_ui.gd", "res://ui/bag_ui.gd", "res://ui/hd2d_menu_icons.gd", "res://ui/amber_hd2d_theme.tres"]:
		checks += 1
		if not ResourceLoader.exists(ui_path):
			errors.append("[ERROR] Missing HD-2D Pause/Bag UI resource '%s'" % ui_path)
	checks += 1
	if BagPopup.POCKETS.size() != 7:
		errors.append("[ERROR] BagPopup.POCKETS expected 7 pockets, found %d" % BagPopup.POCKETS.size())
	checks += 1
	if MissionManager == null:
		errors.append("[ERROR] MissionManager autoload is missing!")
	else:
		for m_key in MissionManager.MISSION_CATALOG.keys():
			var m_def: Dictionary = MissionManager.MISSION_CATALOG[m_key] as Dictionary
			var mid := str(m_def.get("id", str(m_key)))
			checks += 1
			if mid.is_empty():
				errors.append("[ERROR] MissionManager.MISSION_CATALOG has entry with empty id")
			var r_items: Dictionary = m_def.get("reward_items", {}) as Dictionary
			for rk in r_items.keys():
				checks += 1
				var rk_s := str(rk).strip_edges().to_lower()
				var known_item: bool = (
					GameState.RECOVERY_ITEMS.has(rk_s)
					or GameState.BOTANY_ITEMS.has(rk_s)
					or GameState.CATCH_ORBS_CATALOG.has(rk_s)
					or GameState.HELD_RELIC_CATALOG.has(rk_s)
					or GameState.BERRIES.has(rk_s)
					or GameState.TM_CATALOG.has(rk_s)
					or GameState.FOSSIL_CATALOG.has(rk_s)
					or GameState.FIELD_GEAR_CATALOG.has(rk_s)
				)
				if not known_item:
					errors.append("[ERROR] Mission '%s' reward item '%s' missing from GameState catalogs" % [mid, rk_s])

	# DialogueDatabase & AmbientBarkBubble Integrity Audit (Zero "Check Route 1!" fallback, zero sign barks)
	var req_db_ids: Array[String] = [
		"rival_vex",
		"north_arch_route1_sign",
		"basalt_town_scout",
		"basalt_botanist",
		"basalt_old_angler",
		"basalt_youngster",
		"basalt_lab_plaque",
		"basalt_greenhouse_sign",
		"basalt_medbay_sign",
		"basalt_directory_sign",
		"route1_trail_sign",
	]
	for did in req_db_ids:
		checks += 1
		if not DialogueDatabase.has_entry(did):
			errors.append("[ERROR] DialogueDatabase missing required entry '%s'" % did)
			continue
		var entry := DialogueDatabase.get_dialogue(did)
		var lines := entry.get("lines", PackedStringArray()) as PackedStringArray
		checks += 1
		if lines.is_empty():
			errors.append("[ERROR] DialogueDatabase entry '%s' has empty dialogue lines" % did)
		var bk := DialogueDatabase.get_bark(did)
		checks += 1
		if bk.contains("Check Route 1") or str(lines).contains("Check Route 1"):
			errors.append("[ERROR] DialogueDatabase entry '%s' contains banned fallback 'Check Route 1!'" % did)
		if DialogueDatabase.SIGN_AND_PROP_IDS.has(did):
			checks += 1
			if DialogueDatabase.allows_ambient_bark(did) or not bk.is_empty():
				errors.append("[ERROR] Signpost entry '%s' must NEVER allow ambient barks" % did)

	# Starter Lv. 5 3-Move Kits (with immediate STAB move!) & Level-Up Learnsets Audit
	var starter_lv5_specs: Dictionary = {
		"kindlony": { "lv5": ["scratch", "growl", "ember"], "lv9": "quick_attack", "lv12": "flame_charge", "lv15": "fire_fang" },
		"finnyx":   { "lv5": ["tackle", "tail_whip", "water_gun"], "lv9": "aqua_jet", "lv12": "water_pulse", "lv15": "bite" },
		"cycylo":   { "lv5": ["pound", "leer", "leafage"], "lv9": "vine_whip", "lv12": "razor_leaf", "lv15": "synthesis" },
	}
	for sp_id in starter_lv5_specs.keys():
		var spec: Dictionary = starter_lv5_specs[sp_id] as Dictionary
		var lv5_moves := GameState.get_default_moves_for_level(str(sp_id), 5)
		var exp_lv5: Array = spec["lv5"] as Array
		checks += 1
		if lv5_moves.size() != exp_lv5.size() or lv5_moves[0] != str(exp_lv5[0]) or lv5_moves[1] != str(exp_lv5[1]) or lv5_moves[2] != str(exp_lv5[2]):
			errors.append("[ERROR] Starter '%s' Lv.5 moves=%s (expected %s)" % [str(sp_id), str(lv5_moves), str(exp_lv5)])
		for lv_k in [9, 12, 15]:
			var req_m := str(spec["lv%d" % lv_k])
			checks += 1
			if not MoveDatabase.has_move(req_m):
				errors.append("[ERROR] Starter '%s' Lv.%d move '%s' missing from MoveDatabase" % [str(sp_id), lv_k, req_m])
			checks += 1
			if not GameState.get_moves_learned_at_level(str(sp_id), lv_k).has(req_m):
				errors.append("[ERROR] Starter '%s' learnset missing '%s' at Lv.%d" % [str(sp_id), req_m, lv_k])

	# HD-2D Terrain, Tree, Cliff & Shoreline Overhaul Assets Audit
	for prop_path in [
		"res://scenes/props/HD2DTree.tscn",
		"res://scenes/props/BasaltCliffCluster.tscn",
		"res://shaders/hd2d_foliage_sway.gdshader",
		"res://shaders/hd2d_shore_foam.gdshader",
		"res://assets/props/hd2d_foliage/cycad_trunk.png",
		"res://assets/props/hd2d_foliage/cycad_fronds_front.png",
		"res://assets/props/hd2d_foliage/triassic_pine_trunk.png",
		"res://assets/props/hd2d_foliage/triassic_pine_canopy_mid.png",
		"res://assets/props/hd2d_foliage/triassic_broadleaf_canopy_mid.png",
		"res://assets/props/hd2d_foliage/hanging_vines_a.png",
		"res://assets/props/hd2d_foliage/cliff_moss_lip.png",
		"res://assets/props/hd2d_foliage/reeds_cattails_a.png",
		"res://assets/props/hd2d_foliage/lily_pad_blossom.png",
		"res://assets/props/hd2d_foliage/mossy_stone_sprite.png",
	]:
		checks += 1
		if not ResourceLoader.exists(prop_path):
			errors.append("[ERROR] Missing HD-2D terrain/foliage asset '%s'" % prop_path)

	# Full-Roster Sprite & Cry Overhaul Audit (all Mesozoic SPECIES_BASE_DATA entries)
	checks += 1
	if not ResourceLoader.exists("res://scripts/hd2d/pmd_sprite_controller.gd"):
		errors.append("[ERROR] Missing PMDSpriteController script 'res://scripts/hd2d/pmd_sprite_controller.gd'")
	checks += 1
	if not ResourceLoader.exists("res://scripts/hd2d/battle_camera.gd"):
		errors.append("[ERROR] Missing BattleCamera script 'res://scripts/hd2d/battle_camera.gd'")
	checks += 1
	if AudioServer.get_bus_index("SFX_CRY") < 0:
		errors.append("[ERROR] Missing SFX_CRY audio bus for Full-Roster Cry Overhaul")
	for raw_sp_id in GameState.SPECIES_BASE_DATA.keys():
		var sp_id := str(raw_sp_id).strip_edges().to_lower()
		var sp_cutout := "res://assets/sprites/cutouts/%s.png" % sp_id
		checks += 1
		if not ResourceLoader.exists(sp_cutout):
			errors.append("[ERROR] Full-Roster Sprite missing normalized 96x96 cutout '%s'" % sp_cutout)
		var sp_cry_ogg := "res://assets/audio/cries/%s.ogg" % sp_id
		var sp_cry_wav := "res://assets/audio/cries/%s.wav" % sp_id
		checks += 1
		if not ResourceLoader.exists(sp_cry_ogg) and not ResourceLoader.exists(sp_cry_wav):
			errors.append("[ERROR] Full-Roster Cry missing .ogg/.wav '%s'" % sp_cry_ogg)
		elif AudioManager != null:
			checks += 1
			if not AudioManager.has_playable_cry(sp_id):
				errors.append("[ERROR] AudioManager cannot play layered cry for '%s'" % sp_id)

	# Infinite Fusion Sprite Pipeline & Authentic -6 dB Pokémon Cries Importer Audit
	for if_res in [
		"res://systems/fusion_sprite_loader.gd",
		"res://assets/sprites/fusions/6.25.png",
		"res://assets/sprites/fusions/6.9.png",
		"res://assets/audio/cries/pokemon/pikachu.ogg",
		"res://assets/audio/cries/pokemon/charizard.ogg",
		"res://assets/audio/cries/pokemon/blastoise.ogg",
		"res://assets/audio/cries/pokemon/oricorio_2.ogg",
	]:
		checks += 1
		if not ResourceLoader.exists(if_res):
			errors.append("[ERROR] Missing Infinite Fusion / Canon Cry asset '%s'" % if_res)
	checks += 1
	if not FileAccess.file_exists("res://assets/sprites/fusions/_fusion_cache_manifest.json"):
		errors.append("[ERROR] Missing FusionSpriteImporter manifest 'res://assets/sprites/fusions/_fusion_cache_manifest.json'")
	checks += 1
	if not FileAccess.file_exists("res://assets/audio/cries/pokemon/_cry_manifest.json"):
		errors.append("[ERROR] Missing CryImporter manifest 'res://assets/audio/cries/pokemon/_cry_manifest.json'")

	# Audio Bus Layout & Canonical audio_cues.json Manifest Audit
	checks += 1
	if not ResourceLoader.exists("res://default_bus_layout.tres"):
		errors.append("[ERROR] Missing dedicated bus layout 'res://default_bus_layout.tres'")
	checks += 1
	if not FileAccess.file_exists("res://data/audio_cues.json"):
		errors.append("[ERROR] Missing canonical audio cues manifest 'res://data/audio_cues.json'")
	else:
		var cues_raw := FileAccess.get_file_as_string("res://data/audio_cues.json")
		var cues_parsed: Variant = JSON.parse_string(cues_raw)
		if not (cues_parsed is Dictionary):
			errors.append("[ERROR] Invalid JSON in 'res://data/audio_cues.json'")
		else:
			for sec in ["bgm", "ambient", "sfx", "jingles"]:
				var tbl: Variant = (cues_parsed as Dictionary).get(sec, {})
				if tbl is Dictionary:
					for ck in (tbl as Dictionary).keys():
						var entry: Variant = (tbl as Dictionary)[ck]
						if entry is Dictionary:
							var cp := str((entry as Dictionary).get("path", "")).strip_edges()
							checks += 1
							if cp.is_empty() or (not ResourceLoader.exists(cp) and not FileAccess.file_exists(cp)):
								errors.append("[ERROR] audio_cues.json [%s.%s] missing audio file '%s'" % [sec, str(ck), cp])

	# Med-Bay 1F Cozy Pokémon Center Overhaul Audit (HealingTray + Warm Natural Dialogue)
	for mb_res in [
		"res://scenes/props/HealingTray.tscn",
		"res://scenes/props/healing_tray.gd",
		"res://overworld/interiors/med_bay_interior.tscn",
		"res://overworld/interiors/medbay_2f.tscn",
		"res://assets/characters/bw2/vex_trainer.png",
		"res://assets/characters/bw2/rival_vex_walk.png",
		"res://assets/characters/bw2/portraits/vex_portrait.png",
	]:
		checks += 1
		if not ResourceLoader.exists(mb_res):
			errors.append("[ERROR] Missing Med-Bay 1F overhaul resource '%s'" % mb_res)
	for mb_dlg_id in ["medbay_nurse", "medbay_mart_clerk", "medbay_amberbox_pc", "medbay_waiting_npc"]:
		checks += 1
		var mb_entry := DialogueDatabase.get_dialogue(mb_dlg_id)
		if mb_entry.is_empty():
			errors.append("[ERROR] DialogueDatabase missing Med-Bay 1F entry '%s'" % mb_dlg_id)
		elif mb_dlg_id == "medbay_nurse":
			checks += 1
			if str(mb_entry.get("greeting", "")).is_empty() or str(mb_entry.get("during_heal", "")).is_empty() or str(mb_entry.get("after_heal", "")).is_empty():
				errors.append("[ERROR] DialogueDatabase['medbay_nurse'] missing greeting/during_heal/after_heal text")

	return checks


func _audit_wild_encounter_tables(errors: Array[String], _warnings: Array[String]) -> int:
	## Audits ALL tall-grass, nocturnal, fishing, weather, berry ambush, and honey-tree encounter tables:
	##  - Zero starters (kindlony/finnyx/cycylo/pyrodon/tidalyx/verdalo) anywhere in standard wild tables.
	##  - Every referenced species exists in species_data, has >= 2 valid low-level moves, a sprite texture, and a playable cry.
	var checks: int = 0
	PortedDexLoader.ensure_loaded()
	var checked_species: Dictionary = {} # sp_id -> min_test_level

	var record_entry := func(src: String, sp_id: String, min_lv: int) -> void:
		var clean_sp := sp_id.strip_edges().to_lower()
		checks += 1
		if clean_sp.is_empty() or not GameState.has_species(clean_sp):
			errors.append("[ERROR] WildTable '%s' references missing species_id '%s'" % [src, sp_id])
			return
		checks += 1
		if HabitatEncounterTables.is_starter_species(clean_sp):
			errors.append("[ERROR] WildTable '%s' contains banned starter species '%s'" % [src, clean_sp])
			return
		if not checked_species.has(clean_sp) or min_lv < int(checked_species[clean_sp]):
			checked_species[clean_sp] = maxi(3, min_lv)

	for hz_key in GameState.HABITAT_ENCOUNTERS.keys():
		var h_dict: Dictionary = GameState.HABITAT_ENCOUNTERS[hz_key] as Dictionary
		for raw_e in (h_dict.get("pool", []) as Array):
			if raw_e is Dictionary:
				var ed := raw_e as Dictionary
				record_entry.call("HABITAT:" + str(hz_key), str(ed.get("species_id", "")), int(ed.get("min_lvl", 3)))

	for nh_key in HabitatEncounterTables.NOCTURNAL_HABITAT_POOLS.keys():
		for raw_e in (HabitatEncounterTables.NOCTURNAL_HABITAT_POOLS[nh_key] as Array):
			if raw_e is Dictionary:
				var ed := raw_e as Dictionary
				record_entry.call("NIGHT:" + str(nh_key), str(ed.get("species_id", "")), int(ed.get("min_lvl", 4)))

	for nf_key in HabitatEncounterTables.NOCTURNAL_FISHING_POOLS.keys():
		for raw_e in (HabitatEncounterTables.NOCTURNAL_FISHING_POOLS[nf_key] as Array):
			if raw_e is Dictionary:
				var ed := raw_e as Dictionary
				record_entry.call("NIGHT_FISH:" + str(nf_key), str(ed.get("species_id", "")), int(ed.get("min_lv", 5)))

	for w_key in HabitatEncounterTables.WEATHER_EXCLUSIVE_ENCOUNTERS.keys():
		var wd: Dictionary = HabitatEncounterTables.WEATHER_EXCLUSIVE_ENCOUNTERS[w_key] as Dictionary
		record_entry.call("WEATHER:" + str(w_key), str(wd.get("species_id", "")), 5)
		for raw_c in (wd.get("canon_species", []) as Array):
			record_entry.call("WEATHER_CANON:" + str(w_key), str(raw_c), 5)

	for fz_key in FishingManager.ZONE_FISHING_TABLES.keys():
		var rods: Dictionary = FishingManager.ZONE_FISHING_TABLES[fz_key] as Dictionary
		for rk in rods.keys():
			for raw_e in (rods[rk] as Array):
				if raw_e is Dictionary:
					var ed := raw_e as Dictionary
					record_entry.call("FISH:%s:%s" % [str(fz_key), str(rk)], str(ed.get("species_id", "")), int(ed.get("min_lv", 4)))

	for csp in TreeEncounterTables.CANOPY_AMBUSH_EARLY:
		record_entry.call("BERRY_EARLY", csp, 5)
	for csp in TreeEncounterTables.CANOPY_AMBUSH_MID_LATE:
		record_entry.call("BERRY_MID", csp, 5)
	for h_entry in TreeEncounterTables.HONEY_SPECIES_TABLE:
		record_entry.call("HONEY_TREE", str(h_entry.get("species_id", "")), 5)

	# Verify every unique wild encounter species has valid moves (>= 2 moves, zero nulls), sprite texture, and playable cry!
	for sp_id in checked_species.keys():
		var lv: int = int(checked_species[sp_id])
		var moves := GameState.get_default_moves_for_level(str(sp_id), lv)
		checks += 1
		if moves.size() < 2:
			errors.append("[ERROR] Wild species '%s' at Lv.%d has fewer than 2 moves: %s" % [str(sp_id), lv, str(moves)])
		for mv_id in moves:
			checks += 1
			if mv_id.is_empty() or not MoveDatabase.has_move(mv_id):
				errors.append("[ERROR] Wild species '%s' has null/unknown move '%s'" % [str(sp_id), mv_id])
		checks += 1
		if BW2SpriteAtlas.get_species_texture(str(sp_id)) == null:
			errors.append("[ERROR] Wild species '%s' is missing a valid sprite texture" % str(sp_id))
		checks += 1
		if AudioManager != null and not AudioManager.has_playable_cry(str(sp_id)):
			errors.append("[ERROR] Wild species '%s' is missing a playable cry" % str(sp_id))

	return checks


func _dist_point_to_rect2(pt: Vector2, r: Rect2) -> float:
	var cx := clampf(pt.x, r.position.x, r.position.x + r.size.x)
	var cy := clampf(pt.y, r.position.y, r.position.y + r.size.y)
	return pt.distance_to(Vector2(cx, cy))


func _audit_overworld_tree_spacing(errors: Array[String], warnings: Array[String]) -> int:
	## Automated Polygon Cleanup & Tree Spacing Guard (Basalt Haven + Route 1):
	##  1. Flags ANY two tree/forage nodes inside playable bounds closer than 2.2m (hard overlap error!).
	##  2. Verifies >= 2.5m spacing between playable decorative trees.
	##  3. Verifies >= 3.5m open clearance between ANY Berry Tree / Berry Soil Patch / Honey Tree
	##     and decorative trees, other foraging spots, building walls, fences, water edges, and map cliff bounds!
	var checks: int = 0
	var zone_scenes: Array[Array] = [
		["basalt_haven", "res://scenes/overworld/basalt_haven.tscn"],
		["route_1", "res://scenes/overworld/route_1.tscn"],
	]
	for zs in zone_scenes:
		var zid: String = str(zs[0])
		var spath: String = str(zs[1])
		checks += 1
		if not ResourceLoader.exists(spath):
			errors.append("[ERROR] TreeSpacingAudit missing scene '%s'" % spath)
			continue
		var ps := ResourceLoader.load(spath) as PackedScene
		if ps == null:
			errors.append("[ERROR] TreeSpacingAudit failed loading '%s'" % spath)
			continue
		var st := ps.get_state()
		var forage_nodes: Array[Dictionary] = []
		for ni in range(st.get_node_count()):
			var nname := str(st.get_node_name(ni))
			var script_path := ""
			var pos_2d := Vector2.ZERO
			var has_pos := false
			for pi in range(st.get_node_property_count(ni)):
				var pname := str(st.get_node_property_name(ni, pi))
				if pname == "script":
					var scr: Variant = st.get_node_property_value(ni, pi)
					if scr is Resource:
						script_path = (scr as Resource).resource_path
				elif pname == "position":
					var pv: Variant = st.get_node_property_value(ni, pi)
					if pv is Vector2:
						pos_2d = pv as Vector2
						has_pos = true
			if not has_pos:
				continue
			if script_path.ends_with("berry_tree.gd") or script_path.ends_with("berry_soil_patch.gd") or script_path.ends_with("honey_tree.gd"):
				forage_nodes.append({
					"name": nname,
					"pos_m": pos_2d * HD2DOverworldStage.PX_TO_M,
					"kind": "forage",
				})

		var deco_trees := HD2DOverworldStage.get_playable_decorative_trees(zid)
		var all_nodes: Array[Dictionary] = []
		for fn in forage_nodes:
			all_nodes.append(fn)
		for ti in range(deco_trees.size()):
			var td: Dictionary = deco_trees[ti]
			var p3: Vector3 = td["pos"] as Vector3
			all_nodes.append({
				"name": "%s_DecoTree_%d" % [zid, ti],
				"pos_m": Vector2(p3.x, p3.z),
				"kind": "deco",
			})

		# 1. Pairwise tree/forage clearance audit!
		for i in range(all_nodes.size()):
			for j in range(i + 1, all_nodes.size()):
				var a: Dictionary = all_nodes[i]
				var b: Dictionary = all_nodes[j]
				var dist: float = (a["pos_m"] as Vector2).distance_to(b["pos_m"] as Vector2)
				checks += 1
				if dist < 2.2:
					errors.append("[ERROR] [%s] Tree/Forage OVERLAP (%.2fm < 2.2m): '%s' vs '%s'" % [zid, dist, str(a["name"]), str(b["name"])])
				elif str(a["kind"]) == "forage" or str(b["kind"]) == "forage":
					if dist < 3.5:
						warnings.append("[WARN] [%s] Foraging clearance tight (%.2fm < 3.5m): '%s' vs '%s'" % [zid, dist, str(a["name"]), str(b["name"])])
				elif dist < 2.5:
					warnings.append("[WARN] [%s] Decorative tree spacing tight (%.2fm < 2.5m): '%s' vs '%s'" % [zid, dist, str(a["name"]), str(b["name"])])

		# 2. Foraging alcove >= 3.5m clearance from buildings, fences, water banks & cliff bounds!
		var obs := HD2DOverworldStage.get_zone_clearance_obstacles(zid)
		var p_bounds: Rect2 = obs.get("playable_bounds", Rect2()) as Rect2
		for fn in forage_nodes:
			var fp: Vector2 = fn["pos_m"] as Vector2
			var fname: String = str(fn["name"])
			if p_bounds.size.x > 0.0 and p_bounds.size.y > 0.0:
				var edge_d := minf(
					minf(fp.x - p_bounds.position.x, (p_bounds.position.x + p_bounds.size.x) - fp.x),
					minf(fp.y - p_bounds.position.y, (p_bounds.position.y + p_bounds.size.y) - fp.y)
				)
				checks += 1
				if edge_d < 3.5:
					warnings.append("[WARN] [%s] Foraging '%s' too close to perimeter cliff edge (%.2fm < 3.5m)" % [zid, fname, edge_d])
			for cat in ["buildings", "fences", "water"]:
				for raw_r in (obs.get(cat, []) as Array):
					var r: Rect2 = raw_r as Rect2
					var d_obs := _dist_point_to_rect2(fp, r)
					checks += 1
					if d_obs < 3.5:
						warnings.append("[WARN] [%s] Foraging '%s' too close to %s obstacle (%.2fm < 3.5m)" % [zid, fname, cat, d_obs])

	return checks


func _audit_world_progression_blueprint(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 1
	if WorldProgression == null:
		errors.append("[ERROR] WorldProgression autoload is missing")
		return checks
	var res := WorldProgression.validate_integrity()
	checks += int(res.get("town_count", 0)) + int(res.get("route_count", 0)) + int(res.get("mountain_path_count", 0)) + int(res.get("story_beat_count", 0)) + int(res.get("quest_count", 0))
	if not bool(res.get("ok", false)):
		for e in (res.get("errors", []) as Array):
			errors.append("[ERROR] WorldProgression: %s" % str(e))
	if OS.has_feature("editor") and not FileAccess.file_exists("res://docs/WORLD_PROGRESSION_BIBLE.md"):
		errors.append("[ERROR] Missing res://docs/WORLD_PROGRESSION_BIBLE.md")
	checks += 1
	return checks


func _audit_modular_buildings_and_rest_houses(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	var required_prefabs: PackedStringArray = PackedStringArray([
		"PlayerHouse.tscn", "RivalHouse.tscn", "GinkgoLab.tscn", "MedBay.tscn",
		"Mart.tscn", "MedBayMartCombo.tscn", "CottageSmall.tscn", "RouteCampfireCabin.tscn",
		"StiltHouse.tscn", "ThermalLonghouse.tscn", "CanopyTreehouse.tscn", "CitadelHouse.tscn",
		"ApricornSmithy.tscn", "ExcavationGuildhouse.tscn", "BattleDojo.tscn", "MaritimeMuseum.tscn",
		"FuseCrucibleLab.tscn", "BattleTower.tscn", "TournamentTent.tscn", "SupplyTent.tscn",
		"FerryDock.tscn", "ArenaBasalt.tscn", "ArenaStormGlass.tscn", "ArenaCaldera.tscn",
		"ArenaMire.tscn", "ArenaReef.tscn", "ArenaGlacier.tscn", "ArenaCanopy.tscn",
		"ArenaApex.tscn", "GeyserwindHall.tscn",
	])
	for fname in required_prefabs:
		var ppath := "res://scenes/world/buildings/" + fname
		checks += 1
		if not ResourceLoader.exists(ppath):
			errors.append("[ERROR] Missing modular building prefab '%s'" % ppath)
			continue
		var ps := ResourceLoader.load(ppath) as PackedScene
		checks += 1
		if ps == null:
			errors.append("[ERROR] Failed to load modular prefab '%s'" % ppath)
			continue
		var inst := ps.instantiate()
		checks += 1
		if not (inst is PrehistoricBuildingPrefab):
			errors.append("[ERROR] Modular prefab '%s' root is not PrehistoricBuildingPrefab" % ppath)
			if inst != null:
				inst.free()
			continue
		var pbp := inst as PrehistoricBuildingPrefab
		var spr_p := pbp.prefab_sprite_path.strip_edges()
		if spr_p.is_empty():
			spr_p = str(PrehistoricBuildingPrefab.PREFAB_ART_CATALOG.get(pbp.prefab_kind.strip_edges().to_lower(), ""))
		checks += 1
		if spr_p.is_empty() or not ResourceLoader.exists(spr_p):
			errors.append("[ERROR] Modular prefab '%s' missing sprite '%s'" % [ppath, spr_p])
		checks += 1
		if pbp.interior_scene_path.strip_edges().is_empty() or not ResourceLoader.exists(pbp.interior_scene_path.strip_edges()):
			errors.append("[ERROR] Modular prefab '%s' targets missing interior '%s'" % [ppath, pbp.interior_scene_path])
		inst.free()

	# Audit Route Rest Houses & town_layouts.json
	checks += 1
	if not FileAccess.file_exists("res://data/town_layouts.json"):
		errors.append("[ERROR] Missing res://data/town_layouts.json")

	var rest_cache: Dictionary = {}
	var rest_scenes: PackedStringArray = PackedStringArray([
		"res://scenes/overworld/route_rest_mirewatch.tscn",
		"res://scenes/overworld/route_rest_canopy.tscn",
	])
	for rpath in rest_scenes:
		checks += 1
		if not ResourceLoader.exists(rpath):
			errors.append("[ERROR] Missing route rest house scene '%s'" % rpath)
			continue
		var rinfo := _inspect_overworld_scene(rpath, rest_cache)
		checks += 1
		if not bool(rinfo.get("ok", false)) or not bool(rinfo.get("has_tilemap_layers", false)):
			errors.append("[ERROR] Route rest house '%s' failed layer check" % rpath)
			continue
		for w_dict in (rinfo.get("warps", []) as Array):
			var wd := w_dict as Dictionary
			var ts := str(wd.get("target_scene", "")).strip_edges()
			var tsp := str(wd.get("target_spawn", "")).strip_edges()
			checks += 1
			if ts.is_empty() or not ResourceLoader.exists(ts):
				errors.append("[ERROR] Rest house warp '%s' in '%s' targets missing scene '%s'" % [str(wd.get("name", "?")), rpath, ts])
			elif not tsp.is_empty():
				var ti := _inspect_overworld_scene(ts, rest_cache)
				var sp_map: Dictionary = ti.get("spawns", {}) as Dictionary
				checks += 1
				if not sp_map.has(tsp.to_lower()):
					errors.append("[ERROR] Rest house warp '%s' in '%s' targets missing Marker2D '%s' in '%s'" % [str(wd.get("name", "?")), rpath, tsp, ts])
		for b_dict in (rinfo.get("buildings", []) as Array):
			var bd := b_dict as Dictionary
			var isc := str(bd.get("interior_scene", "")).strip_edges()
			checks += 1
			if isc.is_empty() or not ResourceLoader.exists(isc):
				errors.append("[ERROR] Rest house building '%s' in '%s' targets missing interior '%s'" % [str(bd.get("name", "?")), rpath, isc])

	# Audit zero overlapping building footprints across all 12 settlements + 2 rest houses
	var settlement_paths: PackedStringArray = PackedStringArray([
		"res://scenes/overworld/fernhollow.tscn",
		"res://scenes/overworld/basalt_haven.tscn",
		"res://scenes/overworld/ochrebasin.tscn",
		"res://scenes/overworld/sparkcrag_city.tscn",
		"res://scenes/overworld/ashcradle.tscn",
		"res://scenes/overworld/bogstilt.tscn",
		"res://scenes/overworld/tideglass_cove.tscn",
		"res://scenes/overworld/frosthearth.tscn",
		"res://scenes/overworld/cycad_spire.tscn",
		"res://scenes/overworld/drakeperch.tscn",
		"res://scenes/overworld/rimwatch_camp.tscn",
		"res://scenes/overworld/geyserwind_hall.tscn",
		"res://scenes/overworld/route_rest_mirewatch.tscn",
		"res://scenes/overworld/route_rest_canopy.tscn",
	])
	for spath in settlement_paths:
		if not ResourceLoader.exists(spath):
			continue
		var ps := ResourceLoader.load(spath) as PackedScene
		if ps == null:
			continue
		var inst := ps.instantiate()
		if inst == null:
			continue
		var ysort := inst.get_node_or_null("YSortEntities")
		if ysort != null:
			var rects: Array[Dictionary] = []
			for ch in ysort.get_children():
				if ch is OverworldBuilding:
					var ob := ch as OverworldBuilding
					var fw := ob.footprint_size.x
					var fh := ob.footprint_size.y
					var r := Rect2(ob.position.x - fw * 0.5, ob.position.y - fh, fw, fh)
					rects.append({ "name": ob.name, "rect": r })
			for i in range(rects.size()):
				for j in range(i + 1, rects.size()):
					checks += 1
					var ra: Rect2 = rects[i]["rect"] as Rect2
					var rb: Rect2 = rects[j]["rect"] as Rect2
					if ra.intersects(rb):
						errors.append("[ERROR] Overlapping building footprints in '%s': '%s' %s vs '%s' %s" % [spath, str(rects[i]["name"]), str(ra), str(rects[j]["name"]), str(rb)])
		inst.free()

	return checks


func _audit_living_towns(errors: Array[String], _warnings: Array[String]) -> int:
	## Audits the 'Living Towns' pass across all 12 Kindle Isles settlements & 2 Route Rest Houses:
	##  1. Confirms all 4 biome ambient .ogg loops exist on disk.
	##  2. Confirms every settlement mounts a bronze TownNoticeBoard, >= 2 reactive TownWalkerNPCs
	##     in major towns (>= 1 in rest cabins), and zero walkers/dinos inside building exclusion rects.
	var checks: int = 0
	for amb_key in ["amb_coastal_waves", "amb_forge_quarry", "amb_mountain_wind", "amb_marsh_crickets"]:
		var apath := "res://assets/audio/ambient/%s.ogg" % amb_key
		checks += 1
		if not ResourceLoader.exists(apath) and not FileAccess.file_exists(apath):
			errors.append("[ERROR] Missing biome ambient soundscape '%s'" % apath)

	var living_scenes: Array[Array] = [
		["fernhollow", "res://scenes/overworld/fernhollow.tscn", 2],
		["basalt_haven", "res://scenes/overworld/basalt_haven.tscn", 2],
		["ochrebasin", "res://scenes/overworld/ochrebasin.tscn", 2],
		["sparkcrag_city", "res://scenes/overworld/sparkcrag_city.tscn", 2],
		["ashcradle", "res://scenes/overworld/ashcradle.tscn", 2],
		["bogstilt", "res://scenes/overworld/bogstilt.tscn", 2],
		["tideglass_cove", "res://scenes/overworld/tideglass_cove.tscn", 2],
		["frosthearth", "res://scenes/overworld/frosthearth.tscn", 2],
		["cycad_spire", "res://scenes/overworld/cycad_spire.tscn", 2],
		["drakeperch", "res://scenes/overworld/drakeperch.tscn", 2],
		["rimwatch_camp", "res://scenes/overworld/rimwatch_camp.tscn", 2],
		["geyserwind_hall", "res://scenes/overworld/geyserwind_hall.tscn", 2],
		["route_rest_mirewatch", "res://scenes/overworld/route_rest_mirewatch.tscn", 1],
		["route_rest_canopy", "res://scenes/overworld/route_rest_canopy.tscn", 1],
	]
	for entry in living_scenes:
		var zid: String = str(entry[0])
		var spath: String = str(entry[1])
		var min_reactive: int = int(entry[2])
		checks += 1
		if LivingTownsPopulator.get_ambient_cue_for_zone(zid).is_empty():
			errors.append("[ERROR] LivingTowns missing biome ambient mapping for '%s'" % zid)
		var ps := ResourceLoader.load(spath) as PackedScene
		if ps == null:
			continue
		var z := ps.instantiate() as OverworldZone2D
		if z == null:
			continue
		z.ysort_entities = z.get_node_or_null("YSortEntities") as Node2D
		LivingTownsPopulator.populate_zone(z)
		var notice_count: int = 0
		var reactive_count: int = 0
		var building_rects: Array[Rect2] = []
		if z.ysort_entities != null:
			for ch in z.ysort_entities.get_children():
				if ch is OverworldBuilding:
					var ob := ch as OverworldBuilding
					building_rects.append(Rect2(ob.position.x - ob.footprint_size.x * 0.5, ob.position.y - ob.footprint_size.y, ob.footprint_size.x, ob.footprint_size.y))
			for ch in z.ysort_entities.get_children():
				if ch is TownNoticeBoard:
					notice_count += 1
				elif ch is TownWalkerNPC:
					var w := ch as TownWalkerNPC
					if w.reactive_mode != "none":
						reactive_count += 1
					for wp in w.patrol_waypoints:
						checks += 1
						for br in building_rects:
							if br.has_point(wp):
								errors.append("[ERROR] TownWalkerNPC '%s' in '%s' has blocked waypoint %s inside building %s" % [w.name, zid, str(wp), str(br)])
		checks += 2
		if notice_count < 1:
			errors.append("[ERROR] Settlement '%s' missing TownNoticeBoard" % zid)
		if reactive_count < min_reactive:
			errors.append("[ERROR] Settlement '%s' has %d reactive NPCs (expected >= %d)" % [zid, reactive_count, min_reactive])
		z.free()

	return checks


func _audit_narrative_expansion_and_quests(errors: Array[String], _warnings: Array[String]) -> int:
	## Validates Infinite Fusion reaction pools, 6 Town Notice Board micro-quests + reward IDs,
	## B2W2/Platinum 3-stage trainer dialogue JSON, 4 Era/Accord lore myths, Splicer/Lore NPCs,
	## and Mystery Dungeon follower interaction banks.
	var checks: int = 0

	# 1. town_narrative_expansion.json structure
	var ndb := DialogueDatabase.load_narrative_expansion_db(true)
	checks += 1
	if ndb.is_empty():
		errors.append("[ERROR] Missing or invalid JSON: res://data/town_narrative_expansion.json")
		return checks

	var fr: Dictionary = ndb.get("fusion_reactions", {}) as Dictionary
	var personas: Dictionary = fr.get("personas", {}) as Dictionary
	for p_key in ["splicer_researcher", "curious_kid", "skeptical_elder"]:
		checks += 1
		if not personas.has(p_key):
			errors.append("[ERROR] town_narrative_expansion.json missing fusion persona '%s'" % p_key)
			continue
		var pd: Dictionary = personas[p_key] as Dictionary
		for tier in ["triple", "double", "non_fused"]:
			checks += 1
			var arr: Variant = pd.get(tier, [])
			if not (arr is Array) or (arr as Array).is_empty():
				errors.append("[ERROR] Fusion persona '%s' missing non-empty '%s' lines" % [p_key, tier])

	# 2. All 6 Town Notice Board Micro-Quests & reward item IDs
	var mqs: Dictionary = ndb.get("micro_quests", {}) as Dictionary
	for q_zone in ["basalt_haven", "ochrebasin", "fernhollow", "tideglass_cove", "cycad_spire", "frosthearth"]:
		checks += 1
		if not mqs.has(q_zone):
			errors.append("[ERROR] Missing Town Notice Board micro-quest for zone '%s'" % q_zone)
			continue
		var qd: Dictionary = mqs[q_zone] as Dictionary
		if str(qd.get("id", "")).strip_edges().is_empty() or str(qd.get("title", "")).strip_edges().is_empty():
			errors.append("[ERROR] Micro-quest for '%s' missing id/title" % q_zone)
		var r_items: Variant = qd.get("reward_items", [])
		if r_items is Array:
			for raw_ri in (r_items as Array):
				if raw_ri is Dictionary:
					var iid := str((raw_ri as Dictionary).get("id", "")).strip_edges().to_lower()
					checks += 1
					var valid_id := (
						GameState.CATCH_ORBS_CATALOG.has(iid)
						or GameState.HELD_RELIC_CATALOG.has(iid)
						or iid in ["dna_reverser", "amber_reverser", "oran_sap_berry", "sitrus_berry"]
					)
					if not valid_id:
						errors.append("[ERROR] Micro-quest '%s' references unknown reward item '%s'" % [q_zone, iid])

	# 3. All 4 Era / Caldera / Accord Lore myths
	var lore_map: Dictionary = ndb.get("era_accord_lore", {}) as Dictionary
	for myth_id in ["myth_triassic_jurassic", "myth_cretaceous_comet", "myth_worldhearth", "myth_the_accord"]:
		checks += 1
		if not lore_map.has(myth_id):
			errors.append("[ERROR] Missing Era/Accord lore entry '%s'" % myth_id)
		else:
			var ml: Variant = (lore_map[myth_id] as Dictionary).get("lines", [])
			if not (ml is Array) or (ml as Array).is_empty():
				errors.append("[ERROR] Lore entry '%s' has empty lines" % myth_id)

	# 4. B2W2/Platinum 3-stage trainer dialogue JSON (all 5 archetypes)
	var bdb := DialogueDatabase.load_battle_dialogue_db(true)
	checks += 1
	if bdb.is_empty():
		errors.append("[ERROR] Missing or invalid JSON: res://data/battle_dialogue.json")
	else:
		var archs: Dictionary = bdb.get("trainer_archetypes", {}) as Dictionary
		for a_key in ["ruin_maniac", "storm_chaser", "reef_diver", "veteran_tamer", "team_talon_grunt"]:
			checks += 1
			if not archs.has(a_key):
				errors.append("[ERROR] battle_dialogue.json missing trainer archetype '%s'" % a_key)
				continue
			var ad: Dictionary = archs[a_key] as Dictionary
			var pre_ok := ad.get("pre_battle") is Array and not (ad["pre_battle"] as Array).is_empty()
			var def_ok := not str(ad.get("in_battle_defeat", "")).strip_edges().is_empty()
			var post_ok := ad.get("post_battle") is Array and not (ad["post_battle"] as Array).is_empty()
			if not (pre_ok and def_ok and post_ok):
				errors.append("[ERROR] Trainer archetype '%s' missing 3-stage pre/defeat/post lines" % a_key)

	# 5. Mystery Dungeon follower interaction sanity across key biomes & weather
	var test_fol := {
		"species_id": "kindlony",
		"name": "Kindlony",
		"types": ["fire"],
		"type": "Fire",
		"is_fused": false,
		"is_triple_fused": false,
		"hp": 24,
		"max_hp": 24,
		"status": "",
		"is_shiny": false,
	}
	for probe in [["frosthearth", "clear", false], ["ashcradle", "clear", false], ["basalt_haven", "rain", false], ["fernhollow", "clear", true]]:
		checks += 1
		var rx := DialogueDatabase.build_follower_interaction(test_fol, str(probe[0]), str(probe[1]), false, bool(probe[2]))
		if str(rx.get("text", "")).strip_edges().is_empty():
			errors.append("[ERROR] Follower interaction returned empty text for %s" % str(probe))

	return checks


func _audit_character_archetype_registry(errors: Array[String], _warnings: Array[String]) -> int:
	## Audits CharacterArchetypeRegistry (res://data/character_archetypes.json):
	##  1. Confirms all 8 modernized HD-2D archetypes + core story archetypes exist with valid
	##     overworld_sprite_frames, all 4 expression portraits (neutral/happy/surprised/angry),
	##     battle_sprite, voice_blip_pitch, and dialogue_bank_id.
	##  2. Verifies inline [mood=...] parser strips raw tags cleanly and emits character-index cues.
	##  3. Audits all 12 settlements + 2 rest houses + route trainers confirming 0 missing/fallback
	##     portraits and 100% archetype-to-dialogue alignment.
	var checks: int = 0
	var reg := CharacterArchetypeRegistry.ensure_loaded(true)
	checks += 1
	if reg.is_empty():
		errors.append("[ERROR] Missing or invalid JSON: res://data/character_archetypes.json")
		return checks

	var archs: Dictionary = reg.get("archetypes", {}) as Dictionary
	var required_modernized: Array[String] = [
		"paleo_tech_guy",
		"trial_guide",
		"youngster",
		"splicer_geek",
		"ruin_maniac",
		"reef_diver",
		"campfire_lorekeeper",
		"team_talon_grunt",
	]
	for req_id in required_modernized:
		checks += 1
		if not archs.has(req_id):
			errors.append("[ERROR] CharacterArchetypeRegistry missing required archetype '%s'" % req_id)

	for raw_id in archs.keys():
		var aid := str(raw_id)
		var entry: Dictionary = archs[raw_id] as Dictionary
		var sheet_p := str(entry.get("overworld_sprite_frames", "")).strip_edges()
		checks += 1
		if sheet_p.is_empty() or (not FileAccess.file_exists(sheet_p) and not ResourceLoader.exists(sheet_p)):
			errors.append("[ERROR] Archetype '%s' missing overworld_sprite_frames '%s'" % [aid, sheet_p])

		var pmap: Dictionary = entry.get("dialogue_portraits", {}) as Dictionary
		for mood in CharacterArchetypeRegistry.VALID_MOODS:
			checks += 1
			var mp := str(pmap.get(mood, "")).strip_edges()
			if mp.is_empty() or (not FileAccess.file_exists(mp) and not ResourceLoader.exists(mp)):
				errors.append("[ERROR] Archetype '%s' missing portrait '%s' (%s)" % [aid, mood, mp])

		var b_sp := str(entry.get("battle_sprite", "")).strip_edges()
		checks += 1
		if b_sp.is_empty() or (not FileAccess.file_exists(b_sp) and not ResourceLoader.exists(b_sp)):
			errors.append("[ERROR] Archetype '%s' missing battle_sprite '%s'" % [aid, b_sp])

		var pitch := float(entry.get("voice_blip_pitch", 0.0))
		checks += 1
		if pitch < 0.70 or pitch > 1.40:
			errors.append("[ERROR] Archetype '%s' voice_blip_pitch out of range: %.2f" % [aid, pitch])

		var dbank := str(entry.get("dialogue_bank_id", "")).strip_edges()
		checks += 1
		if dbank.is_empty():
			errors.append("[ERROR] Archetype '%s' missing dialogue_bank_id" % aid)

	# Verify inline [mood=...] parser strips raw tags & resolves mid-line cues
	var parsed_test := CharacterArchetypeRegistry.parse_mood_tags("[mood=surprised]Whoa! [mood=happy]Look at that!")
	checks += 2
	if str(parsed_test.get("clean_text", "")).contains("[mood="):
		errors.append("[ERROR] parse_mood_tags failed to strip inline [mood=...] tags")
	if str(CharacterArchetypeRegistry.get_mood_for_char_count(parsed_test, 0)) != "surprised" or str(CharacterArchetypeRegistry.get_mood_for_char_count(parsed_test, -1)) != "happy":
		errors.append("[ERROR] parse_mood_tags failed mid-line expression cue resolution")

	# Audit 100% of NPCs & trainers across all 12 settlements, 2 rest cabins & key routes
	var audit_scenes: Array[String] = [
		"res://scenes/overworld/fernhollow.tscn",
		"res://scenes/overworld/basalt_haven.tscn",
		"res://scenes/overworld/ochrebasin.tscn",
		"res://scenes/overworld/sparkcrag_city.tscn",
		"res://scenes/overworld/ashcradle.tscn",
		"res://scenes/overworld/bogstilt.tscn",
		"res://scenes/overworld/tideglass_cove.tscn",
		"res://scenes/overworld/frosthearth.tscn",
		"res://scenes/overworld/cycad_spire.tscn",
		"res://scenes/overworld/drakeperch.tscn",
		"res://scenes/overworld/rimwatch_camp.tscn",
		"res://scenes/overworld/geyserwind_hall.tscn",
		"res://scenes/overworld/route_rest_mirewatch.tscn",
		"res://scenes/overworld/route_rest_canopy.tscn",
		"res://scenes/overworld/route_1.tscn",
	]
	for spath in audit_scenes:
		var ps := ResourceLoader.load(spath) as PackedScene
		if ps == null:
			continue
		var z := ps.instantiate() as OverworldZone2D
		if z == null:
			continue
		z.ysort_entities = z.get_node_or_null("YSortEntities") as Node2D
		LivingTownsPopulator.populate_zone(z)
		if z.ysort_entities != null:
			for ch in z.ysort_entities.get_children():
				if ch is DynamicLoreNPC and (ch as DynamicLoreNPC).prop_style == "npc":
					var npc := ch as DynamicLoreNPC
					var aid := npc.get_resolved_archetype_id()
					checks += 2
					if aid.is_empty() or not archs.has(aid):
						errors.append("[ERROR] NPC '%s' in %s resolved invalid archetype '%s'" % [npc.name, spath.get_file(), aid])
					elif CharacterArchetypeRegistry.get_portrait_path(aid, "neutral").is_empty():
						errors.append("[ERROR] NPC '%s' in %s missing neutral portrait for archetype '%s'" % [npc.name, spath.get_file(), aid])
				elif ch is OverworldTrainer:
					var tr := ch as OverworldTrainer
					var aid := tr.get_resolved_archetype_id()
					checks += 2
					if aid.is_empty() or not archs.has(aid):
						errors.append("[ERROR] Trainer '%s' in %s resolved invalid archetype '%s'" % [tr.name, spath.get_file(), aid])
					elif CharacterArchetypeRegistry.get_portrait_path(aid, "neutral").is_empty():
						errors.append("[ERROR] Trainer '%s' in %s missing neutral portrait for archetype '%s'" % [tr.name, spath.get_file(), aid])
		z.free()

	return checks


func _audit_overworld_gags(errors: Array[String], warnings: Array[String]) -> int:
	var checks: int = 0
	var gags_path := "res://data/overworld_gags.json"
	checks += 1
	if not FileAccess.file_exists(gags_path):
		errors.append("[ERROR] Missing overworld_gags.json at %s" % gags_path)
		return checks

	var raw_text := FileAccess.get_file_as_string(gags_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	checks += 1
	if not (parsed is Dictionary):
		errors.append("[ERROR] Failed to parse overworld_gags.json as Dictionary")
		return checks

	var root_dict: Dictionary = parsed as Dictionary
	var gags_arr: Variant = root_dict.get("gags", [])
	checks += 1
	if not (gags_arr is Array):
		errors.append("[ERROR] overworld_gags.json missing 'gags' Array")
		return checks

	var entries: Array = gags_arr as Array
	checks += 1
	if entries.size() != 32:
		errors.append("[ERROR] overworld_gags.json expected exactly 32 gag_id entries, found %d" % entries.size())

	var seen_ids: Dictionary = {}
	var valid_item_ids: Dictionary = { "dna_splicer": true }
	for k in GameState.RECOVERY_ITEMS.keys():
		valid_item_ids[str(k).to_lower()] = true
	for k in GameState.HELD_RELIC_CATALOG.keys():
		valid_item_ids[str(k).to_lower()] = true
	for k in GameState.CATCH_ORBS_CATALOG.keys():
		valid_item_ids[str(k).to_lower()] = true
	for k in GameState.KEY_ITEMS_CATALOG.keys():
		valid_item_ids[str(k).to_lower()] = true

	for raw_e in entries:
		if not (raw_e is Dictionary):
			errors.append("[ERROR] overworld_gags.json contains non-Dictionary entry")
			continue
		var entry: Dictionary = raw_e as Dictionary
		var gid := str(entry.get("gag_id", "")).strip_edges().to_lower()
		checks += 2
		if gid.is_empty():
			errors.append("[ERROR] overworld_gags.json entry missing gag_id")
			continue
		if seen_ids.has(gid):
			errors.append("[ERROR] Duplicate gag_id '%s' in overworld_gags.json" % gid)
		seen_ids[gid] = entry

		var flag_key := str(entry.get("flag_key", "")).strip_edges()
		checks += 1
		if flag_key.is_empty():
			errors.append("[ERROR] Gag '%s' missing flag_key" % gid)

		var lines: Variant = entry.get("dialogue_lines", [])
		checks += 1
		if not (lines is Array) or (lines as Array).is_empty():
			errors.append("[ERROR] Gag '%s' has empty dialogue_lines" % gid)
		else:
			for ln in (lines as Array):
				var s := str(ln)
				if s.contains(" G ") or s.contains("Gold"):
					warnings.append("[WARN] Gag '%s' dialogue mentions Gold instead of ₽ Pokédollars: %s" % [gid, s])

		var rewards: Variant = entry.get("reward_items", {})
		if rewards is Dictionary:
			for raw_iid in (rewards as Dictionary).keys():
				var iid := str(raw_iid).strip_edges().to_lower()
				checks += 1
				if iid.is_empty() or not valid_item_ids.has(iid):
					errors.append("[ERROR] Gag '%s' references unknown reward item_id '%s'" % [gid, iid])
		elif rewards is Array:
			for rw in (rewards as Array):
				if rw is Dictionary:
					var iid := str((rw as Dictionary).get("item_id", "")).strip_edges().to_lower()
					checks += 1
					if iid.is_empty() or not valid_item_ids.has(iid):
						errors.append("[ERROR] Gag '%s' references unknown reward item_id '%s'" % [gid, iid])

	# Verify all 12 newly added staple + systemic gag_ids exist
	var required_12: PackedStringArray = PackedStringArray([
		"tech_is_incredible",
		"ginkgo_words_echoed",
		"lucky_vending_machine",
		"comfy_sandals_rookie",
		"clueless_nesting_caretaker",
		"cursed_fusion_fan_club",
		"time_lost_hiker",
		"mirror_match_doppelganger",
		"soft_reset_deja_vu",
		"overleveled_flex",
		"nickname_easter_egg",
		"idle_partner_antics",
	])
	for req_id in required_12:
		checks += 1
		if not seen_ids.has(req_id):
			errors.append("[ERROR] Required gag_id '%s' missing from overworld_gags.json" % req_id)

	# Audit lucky_vending_machine drinks & prices (₽200-₽350)
	if seen_ids.has("lucky_vending_machine"):
		var vm_meta: Dictionary = (seen_ids["lucky_vending_machine"] as Dictionary).get("meta", {}) as Dictionary
		var drinks: Variant = vm_meta.get("drinks", [])
		checks += 1
		if not (drinks is Array) or (drinks as Array).is_empty():
			errors.append("[ERROR] lucky_vending_machine missing drinks catalog in meta")
		else:
			for d in (drinks as Array):
				if d is Dictionary:
					var did := str((d as Dictionary).get("id", (d as Dictionary).get("item_id", ""))).strip_edges().to_lower()
					var pr := int((d as Dictionary).get("price", 0))
					checks += 2
					if not GameState.RECOVERY_ITEMS.has(did):
						errors.append("[ERROR] lucky_vending_machine drink '%s' missing from GameState.RECOVERY_ITEMS" % did)
					if pr < 200 or pr > 350:
						errors.append("[ERROR] lucky_vending_machine drink '%s' price ₽%d outside ₽200-₽350" % [did, pr])

	# Audit GagEncounterManager singleton & indoor-guard consistency
	checks += 1
	if GagEncounterManager == null:
		errors.append("[ERROR] GagEncounterManager autoload is missing")
	else:
		GagEncounterManager.ensure_loaded()
		checks += 2
		if GagEncounterManager.get_gag_count() != 32:
			errors.append("[ERROR] GagEncounterManager loaded %d gags, expected 32" % GagEncounterManager.get_gag_count())
		# Verify indoor guard blocks Bike, Fishing Rod, Bone Flute indoors and allows outdoors
		for test_item in ["paleo_bike", "fishing_rod", "bone_flute"]:
			checks += 3
			if not GagEncounterManager.is_item_blocked_indoors(test_item):
				errors.append("[ERROR] Indoor item guard does not block '%s'" % test_item)
			var out_res := GagEncounterManager.check_indoor_item_guard(test_item, null, false, 0)
			if bool(out_res.get("blocked", false)):
				errors.append("[ERROR] Indoor item guard falsely blocked '%s' outdoors!" % test_item)
			var in_res := GagEncounterManager.check_indoor_item_guard(test_item, null, false, 1)
			if not bool(in_res.get("blocked", false)):
				errors.append("[ERROR] Indoor item guard failed to block '%s' indoors!" % test_item)

	return checks


func _audit_story_landmarks_and_pois(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	var landmark_and_poi_scenes: Array[String] = [
		"res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn",
		"res://scenes/landmarks/SparkcragCaverns.tscn",
		"res://scenes/landmarks/DrakeperchSpire.tscn",
		"res://scenes/landmarks/AshcradleFoundry.tscn",
		"res://scenes/landmarks/WorldhearthDescent.tscn",
		"res://scenes/landmarks/RimwatchAscent.tscn",
		"res://scenes/landmarks/CircuitAmphitheater.tscn",
		"res://scenes/pois/WorldhearthObservatory.tscn",
		"res://scenes/pois/HearthstoneMessHall.tscn",
		"res://scenes/pois/ObsidianOssuary.tscn",
		"res://scenes/pois/KindleMuseum.tscn",
		"res://scenes/pois/GildedAnomalyOutskirts.tscn",
		"res://scenes/pois/ProvingPitRental.tscn",
		"res://scenes/pois/BasaltHavenOutpost.tscn",
		"res://scenes/world/mechanics/DormantAmberLift.tscn",
	]
	for spath in landmark_and_poi_scenes:
		checks += 1
		if not ResourceLoader.exists(spath):
			errors.append("[ERROR] Missing Story Landmark/POI scene: %s" % spath)

	var mech_scripts: Array[String] = [
		"res://scripts/quests/QuestData.gd",
		"res://scripts/world/mechanics/MagnetBoulder.gd",
		"res://scripts/world/mechanics/PressureValve.gd",
		"res://scripts/world/mechanics/AmberLaserBarrier.gd",
		"res://scripts/world/mechanics/DormantAmberLift.gd",
	]
	for mpath in mech_scripts:
		checks += 1
		if not ResourceLoader.exists(mpath):
			errors.append("[ERROR] Missing Quest/Mechanic script: %s" % mpath)

	checks += 1
	if QuestManager == null:
		errors.append("[ERROR] QuestManager autoload is missing")
	else:
		var qids := QuestManager.get_all_quest_ids()
		checks += 2
		if qids.size() < 14:
			errors.append("[ERROR] QuestManager expected >= 14 quests, found %d" % qids.size())
		if QuestManager.AMBER_LIFT_REGISTRY.size() != 4:
			errors.append("[ERROR] QuestManager expected 4 Dormant Amber-Lifts, found %d" % QuestManager.AMBER_LIFT_REGISTRY.size())
		for qid in qids:
			var qd: QuestData = QuestManager.get_quest_data(qid)
			checks += 1
			if qd == null or qd.title.is_empty():
				errors.append("[ERROR] QuestManager invalid QuestData for '%s'" % qid)

	return checks


func _audit_superboss_dialogues_and_themes(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	var req_files: Array[String] = [
		"res://scripts/superboss/SuperbossTrainerData.gd",
		"res://scripts/superboss/SuperbossNPC.gd",
		"res://scenes/pois/CynthiaVilla.tscn",
		"res://scripts/world/pois/cynthia_villa.gd",
		"res://ui/SuperbossRewardModal.tscn",
		"res://ui/superboss_reward_modal.gd",
	]
	for rf in req_files:
		checks += 1
		if not ResourceLoader.exists(rf):
			errors.append("[ERROR] Missing Superboss asset/script: %s" % rf)

	checks += 1
	if not FileAccess.file_exists(RelicManager.HELD_RELICS_JSON_PATH):
		errors.append("[ERROR] Missing held_relics.json at %s" % RelicManager.HELD_RELICS_JSON_PATH)
	else:
		RelicManager.reload_json_relics()
		for rid in RelicManager.SUPERBOSS_RELIC_IDS:
			checks += 3
			if not RelicManager.has_relic_def(rid):
				errors.append("[ERROR] RelicManager missing signature held relic '%s'" % rid)
			if not GameState.HELD_RELIC_CATALOG.has(rid):
				errors.append("[ERROR] GameState.HELD_RELIC_CATALOG missing signature held relic '%s'" % rid)
			if RelicManager.get_relic_icon_texture(rid) == null:
				errors.append("[ERROR] Missing pixel icon for signature held relic '%s'" % rid)

	checks += 1
	if not FileAccess.file_exists(SuperbossTrainerData.DIALOGUES_JSON_PATH):
		errors.append("[ERROR] Missing superboss_dialogues.json at %s" % SuperbossTrainerData.DIALOGUES_JSON_PATH)
		return checks

	SuperbossTrainerData.clear_cache()
	var all_sb: Dictionary = SuperbossTrainerData.load_all_from_json()
	checks += 1
	if all_sb.size() != 7:
		errors.append("[ERROR] Expected 7 superboss trainers in superboss_dialogues.json, found %d" % all_sb.size())

	for key in SuperbossTrainerData.CANONICAL_TRAINER_KEYS:
		checks += 1
		if not all_sb.has(key):
			errors.append("[ERROR] Missing canonical superboss trainer '%s'" % key)
			continue
		var td: SuperbossTrainerData = all_sb[key] as SuperbossTrainerData
		checks += 10
		if td == null or td.dialogue_encounter.is_empty():
			errors.append("[ERROR] Superboss '%s' missing dialogue_encounter" % key)
		if td == null or td.dialogue_ace_toast.strip_edges().is_empty():
			errors.append("[ERROR] Superboss '%s' missing dialogue_ace_toast" % key)
		if td == null or td.dialogue_defeat.is_empty():
			errors.append("[ERROR] Superboss '%s' missing dialogue_defeat" % key)
		if td == null or td.dialogue_rematch.is_empty():
			errors.append("[ERROR] Superboss '%s' missing dialogue_rematch" % key)
		if td == null or td.text_speed_cps <= 0.0:
			errors.append("[ERROR] Superboss '%s' invalid text_speed_cps" % key)
		if td == null or td.first_clear_relic_id.is_empty() or not RelicManager.has_relic_def(td.first_clear_relic_id):
			errors.append("[ERROR] Superboss '%s' invalid first_clear_relic_id" % key)
		if td == null or td.first_clear_bonus_items.is_empty():
			errors.append("[ERROR] Superboss '%s' missing first_clear_bonus_items" % key)
		if td == null or td.outpost_unlock_id.is_empty():
			errors.append("[ERROR] Superboss '%s' missing outpost_unlock_id" % key)
		if td == null or td.trophy_plaque_id.is_empty():
			errors.append("[ERROR] Superboss '%s' missing trophy_plaque_id" % key)
		if td == null or td.rematch_currency <= 0:
			errors.append("[ERROR] Superboss '%s' invalid rematch_currency" % key)
		if td != null:
			for mon in td.team:
				checks += 1
				var sp := str(mon.get("species_id", "")).strip_edges().to_lower()
				if not GameState.has_species(sp):
					errors.append("[ERROR] Superboss '%s' team references unknown species '%s'" % [key, sp])
			if key == "cynthia":
				checks += 2
				if not td.is_ambush_on_enter:
					errors.append("[ERROR] Cynthia must set is_ambush_on_enter = true")
				if td.choice_accept_label.is_empty() or td.choice_decline_label.is_empty():
					errors.append("[ERROR] Cynthia missing first-visit choice box labels")
			elif key == "red":
				checks += 2
				if not td.mute_bgm_to_wind_on_interact:
					errors.append("[ERROR] Red must set mute_bgm_to_wind_on_interact = true")
				if absf(td.text_speed_cps - 18.0) > 0.5:
					errors.append("[ERROR] Red text_speed_cps expected ~18.0, got %.1f" % td.text_speed_cps)
			elif key == "n":
				checks += 1
				if td.text_speed_cps < 60.0:
					errors.append("[ERROR] N text_speed_cps expected fast cadence (~65.0), got %.1f" % td.text_speed_cps)

	return checks


func _audit_paleo_tech_and_wardens(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0

	# 1. Verify all 10 shared carved-bronze 9-slice StyleBoxTexture assets exist
	var paleo_assets: PackedStringArray = PackedStringArray([
		"frame_bronze_outer",
		"plaque_slate_row",
		"plaque_slate_hover",
		"plaque_amber_selected",
		"btn_crimson_bronze",
		"btn_crimson_bronze_focus",
		"portrait_bezel_bronze",
		"portrait_bezel_amber",
		"header_bronze_bar",
		"recessed_slate_pill",
	])
	for aid in paleo_assets:
		var png_path := "res://assets/ui/paleo_tech/%s.png" % aid
		checks += 1
		if not ResourceLoader.exists(png_path):
			errors.append("[ERROR] Missing Paleo-Tech 9-slice PNG: %s" % png_path)
		var sb := MesozoicUIStyle.load_paleo_tech_stylebox(aid)
		checks += 1
		if sb == null or not (sb is StyleBoxTexture) or sb.texture == null:
			errors.append("[ERROR] Failed to build Paleo-Tech StyleBoxTexture for '%s'" % aid)

	# 2. Verify all 8 Elemental Wardens in WardenIntroDirector & WardenRewardModal.tscn
	checks += 1
	if not ResourceLoader.exists("res://scripts/battle/WardenIntroDirector.gd"):
		errors.append("[ERROR] Missing WardenIntroDirector.gd")
	checks += 1
	if not ResourceLoader.exists("res://ui/WardenRewardModal.tscn"):
		errors.append("[ERROR] Missing WardenRewardModal.tscn")
	else:
		var m_ps := load("res://ui/WardenRewardModal.tscn") as PackedScene
		checks += 1
		if m_ps == null:
			errors.append("[ERROR] Failed to load WardenRewardModal.tscn")

	for trial_entry in GameState.APEX_TRIALS:
		var tid := str(trial_entry.get("trial_id", ""))
		var prof := WardenIntroDirector.get_warden_profile(tid)
		checks += 5
		if prof.is_empty():
			errors.append("[ERROR] WardenIntroDirector missing profile for '%s'" % tid)
			continue
		if str(prof.get("elemental_title", "")).strip_edges().is_empty():
			errors.append("[ERROR] Warden '%s' missing elemental_title" % tid)
		var port_path := str(prof.get("portrait_path", "")).strip_edges()
		if port_path.is_empty() or not ResourceLoader.exists(port_path):
			errors.append("[ERROR] Warden '%s' missing portrait_path '%s'" % [tid, port_path])
		if str(prof.get("ace_toast", "")).strip_edges().is_empty():
			errors.append("[ERROR] Warden '%s' missing ace_toast" % tid)
		if str(prof.get("emblem_name", "")).strip_edges().is_empty():
			errors.append("[ERROR] Warden '%s' missing emblem_name" % tid)

	# 3. Verify Kindle Natural History Hall linkage for Fossil Excavation
	checks += 1
	if not ResourceLoader.exists("res://scenes/pois/KindleMuseum.tscn"):
		errors.append("[ERROR] Missing KindleMuseum.tscn for Fossil Excavation Natural History Hall link")

	return checks


func _audit_final_combat_endgame_and_qa(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	var req_paths: PackedStringArray = PackedStringArray([
		"res://scripts/core/BalanceConfig.gd",
		"res://data/balance_config.tres",
		"res://overworld/WildSpawner.gd",
		"res://overworld/overworld_wild_spawner.gd",
		"res://scripts/battle/BossAIProfile.gd",
		"res://scripts/core/ExtinctionManager.gd",
		"res://ui/BattleTowerStreakModal.tscn",
		"res://ui/battle_tower_streak_modal.gd",
		"res://ui/DailyGridUI.tscn",
		"res://ui/daily_grid_ui.gd",
		"res://ui/SettingsUI.tscn",
	])
	if not OS.has_feature("standalone"):
		req_paths.append("res://tools/e2e_smoke_test.gd")
		req_paths.append("res://tools/e2e_smoke_test.tscn")
	for rp in req_paths:
		checks += 1
		if not ResourceLoader.exists(rp) and not FileAccess.file_exists(rp):
			errors.append("[ERROR] Missing Final Polish / Endgame / QA asset: %s" % rp)

	# Verify BalanceConfig resource loads cleanly with canonical XP/Catch/Parry/Dodge & Section 2B Alpha bounds
	checks += 1
	var bal_cfg: BalanceConfig = BalanceConfig.reload_active()
	if (
		bal_cfg == null
		or not is_equal_approx(bal_cfg.bench_exp_share_ratio, 0.50)
		or not is_equal_approx(bal_cfg.perfect_parry_window_sec, 0.18)
		or not is_equal_approx(bal_cfg.dodge_iframes_sec, 0.22)
		or not is_equal_approx(bal_cfg.wild_alpha_base_chance, 0.015)
		or not is_equal_approx(bal_cfg.wild_alpha_post_crest_chance, 0.025)
		or bal_cfg.max_active_wild_alphas_per_zone != 1
		or not is_equal_approx(bal_cfg.wild_alpha_respawn_cooldown_sec, 180.0)
		or bal_cfg.static_alpha_respawn_days != 2
		or not is_equal_approx(bal_cfg.alpha_sprite_scale, 1.35)
	):
		errors.append("[ERROR] BalanceConfig failed to load valid tuning values from res://data/balance_config.tres")

	# Verify BossAIProfile tier resolution across wild, all 8 Wardens, and all 7 Superbosses
	checks += 1
	var wild_prof := BossAIProfile.resolve_for_context({ "battle_type": "wild" })
	if wild_prof.tier != BossAIProfile.Tier.WILD_INSTINCT:
		errors.append("[ERROR] BossAIProfile failed WILD_INSTINCT resolution")
	for trial_entry in GameState.APEX_TRIALS:
		checks += 1
		var wp := BossAIProfile.resolve_for_context({
			"battle_type": "trial",
			"is_trial_boss": true,
			"trial_id": str(trial_entry.get("trial_id", "")),
		})
		if wp.tier != BossAIProfile.Tier.WARDEN_TACTICAL:
			errors.append("[ERROR] BossAIProfile expected WARDEN_TACTICAL for '%s'" % str(trial_entry.get("trial_id", "")))
	for sb_key in SuperbossTrainerData.CANONICAL_TRAINER_KEYS:
		checks += 1
		var sp := BossAIProfile.resolve_for_context({
			"battle_type": "superboss",
			"is_superboss": true,
			"superboss_key": sb_key,
		})
		if sp.tier != BossAIProfile.Tier.SUPERBOSS_APEX:
			errors.append("[ERROR] BossAIProfile expected SUPERBOSS_APEX for '%s'" % sb_key)

	# Verify AudioManager 0.30s crossfade default & BGM .ogg loop metadata
	checks += 1
	if AudioManager != null and AudioManager.DEFAULT_BGM_FADE_SEC > 0.35:
		errors.append("[ERROR] AudioManager.DEFAULT_BGM_FADE_SEC expected <= 0.35s, got %.2fs" % AudioManager.DEFAULT_BGM_FADE_SEC)

	for bgm_dir_path in ["res://assets/audio/bgm", "res://assets/audio/superboss/bgm"]:
		var d := DirAccess.open(bgm_dir_path)
		if d != null:
			d.list_dir_begin()
			var fn := d.get_next()
			while not fn.is_empty():
				if fn.ends_with(".ogg.import"):
					checks += 1
					var imp_txt := FileAccess.get_file_as_string(bgm_dir_path.path_join(fn))
					if not imp_txt.contains("loop=true"):
						errors.append("[ERROR] BGM .ogg.import missing loop=true: %s" % bgm_dir_path.path_join(fn))
				fn = d.get_next()
			d.list_dir_end()

	return checks


func _audit_content_vfx_and_icon_coverage(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	checks += 1
	if not ResourceLoader.exists("res://scripts/battle/MesozoicVFXManager.gd"):
		errors.append("[ERROR] Missing MesozoicVFXManager.gd")
		return checks

	# 1. All Moves: valid vfx_id, sfx_id, and element_type palette
	for mid in MoveDatabase.get_all_move_ids():
		checks += 3
		var mv := MoveDatabase.get_move(mid)
		if mv == null:
			errors.append("[ERROR] MoveDatabase returned null for '%s'" % mid)
			continue
		if mv.vfx_id.is_empty() or not MesozoicVFXManager.has_vfx_archetype(mv.vfx_id):
			errors.append("[ERROR] Move '%s' missing valid MesozoicVFXManager vfx_id ('%s')" % [mid, mv.vfx_id])
		if mv.sfx_id.is_empty():
			errors.append("[ERROR] Move '%s' missing sfx_id" % mid)
		if not MoveDatabase.TYPE_COLORS.has(mv.element_type):
			errors.append("[ERROR] Move '%s' has unknown element_type '%s'" % [mid, mv.element_type])

	# 1b. All 12 Legendary & Mythical 3-Stage Bespoke Signature Moves
	for l_mid in MesozoicVFXManager.LEGENDARY_SIGNATURE_MOVE_IDS:
		checks += 3
		var l_mv := MoveDatabase.get_move(l_mid)
		if l_mv == null:
			errors.append("[ERROR] Missing Legendary signature move '%s' in MoveDatabase" % l_mid)
		else:
			if not l_mv.vfx_id.begins_with("sig_leg_") or not MesozoicVFXManager.has_vfx_archetype(l_mv.vfx_id):
				errors.append("[ERROR] Legendary signature move '%s' invalid vfx_id '%s'" % [l_mid, l_mv.vfx_id])
			if l_mv.sfx_id.is_empty():
				errors.append("[ERROR] Legendary signature move '%s' missing sfx_id" % l_mid)

	# 2. All Abilities: valid registered trigger hook + UI description in GameState.ABILITY_DESCRIPTIONS
	const VALID_TRIGS: PackedStringArray = ["on_entry", "on_hit", "on_take_damage", "on_weather", "on_low_hp", "passive_stat"]
	for aid in AbilityManager.get_all_ability_ids():
		checks += 2
		var trig := AbilityManager.get_ability_trigger_hook(aid)
		if not VALID_TRIGS.has(trig):
			errors.append("[ERROR] Ability '%s' has invalid trigger hook '%s'" % [aid, trig])
		if not GameState.ABILITY_DESCRIPTIONS.has(aid):
			errors.append("[ERROR] Ability '%s' missing Summary UI description in GameState.ABILITY_DESCRIPTIONS" % aid)

	# 3. All Held Relics: valid RelicManager def + res://assets/ui/icons/*.png icon
	RelicManager.ensure_json_relics_loaded()
	for raw_rid in GameState.HELD_RELIC_CATALOG.keys():
		var rid := RelicManager.normalize_id(str(raw_rid))
		checks += 2
		if not RelicManager.has_relic_def(rid):
			errors.append("[ERROR] Held Relic '%s' missing RelicManager definition" % rid)
		var r_icon := HD2DMenuIcons.get_item_icon_path(rid)
		if r_icon.is_empty() or (not FileAccess.file_exists(r_icon) and not ResourceLoader.exists(r_icon)):
			errors.append("[ERROR] Held Relic '%s' missing pixel icon in res://assets/ui/icons/" % rid)

	# 4. All TMs & Centralized TM Distribution System (data/tm_distribution.json, TMCapsule.tscn, ShopUI.tscn, BattleTowerShop.tscn)
	checks += 5
	if not FileAccess.file_exists(TMDistributionDB.DISTRIBUTION_JSON_PATH):
		errors.append("[ERROR] Missing centralized TM distribution registry: %s" % TMDistributionDB.DISTRIBUTION_JSON_PATH)
	if not ResourceLoader.exists("res://scenes/world/mechanics/TMCapsule.tscn"):
		errors.append("[ERROR] Missing overworld TM Capsule scene: res://scenes/world/mechanics/TMCapsule.tscn")
	if not ResourceLoader.exists("res://ui/ShopUI.tscn"):
		errors.append("[ERROR] Missing progression-gated ShopUI scene: res://ui/ShopUI.tscn")
	if not ResourceLoader.exists("res://ui/BattleTowerShop.tscn"):
		errors.append("[ERROR] Missing progression-gated BattleTowerShop scene: res://ui/BattleTowerShop.tscn")
	TMDistributionDB.reload()
	if not TMDistributionDB.are_tms_reusable():
		errors.append("[ERROR] tm_distribution.json must enforce reusable_tms = true")

	for de in TMDistributionDB.get_all_entries():
		var tmid := str(de.get("tm_id", ""))
		var mv_id := str(de.get("move_id", ""))
		checks += 5
		if not GameState.TM_CATALOG.has(tmid):
			errors.append("[ERROR] Distributed TM '%s' missing from GameState.TM_CATALOG" % tmid)
		var mv := MoveDatabase.get_move(mv_id)
		if mv == null:
			errors.append("[ERROR] Distributed TM '%s' references unknown move_id '%s'" % [tmid, mv_id])
		else:
			if mv.vfx_id.is_empty() or not MesozoicVFXManager.has_vfx_archetype(mv.vfx_id):
				errors.append("[ERROR] Distributed TM '%s' move '%s' missing valid VFX" % [tmid, mv_id])
			if mv.sfx_id.is_empty():
				errors.append("[ERROR] Distributed TM '%s' move '%s' missing valid SFX" % [tmid, mv_id])
		var tm_icon := HD2DMenuIcons.get_item_icon_path(tmid)
		if tm_icon.is_empty() or (not FileAccess.file_exists(tm_icon) and not ResourceLoader.exists(tm_icon)):
			errors.append("[ERROR] Distributed TM '%s' missing elemental icon in res://assets/ui/icons/" % tmid)
		var _ok := GameState.can_species_learn_tm("kindlony", tmid)

	for dungeon_id in ["sparkcrag_caverns", "drakeperch_spire", "ashcradle_foundry", "worldhearth_descent", "rimwatch_ascent"]:
		checks += 1
		if TMDistributionDB.get_tm_for_dungeon(dungeon_id).is_empty():
			errors.append("[ERROR] Act 1-3 dungeon '%s' missing overworld_capsule TM in tm_distribution.json" % dungeon_id)

	# 4B. Centralized Held Relic Distribution System (data/held_relics_distribution.json, RelicChest.tscn, RelicAntiquarianUI.tscn, 6 dungeons)
	checks += 5
	if not FileAccess.file_exists(RelicDistributionDB.DISTRIBUTION_JSON_PATH):
		errors.append("[ERROR] Missing centralized Held Relic distribution registry: %s" % RelicDistributionDB.DISTRIBUTION_JSON_PATH)
	if not ResourceLoader.exists("res://scenes/world/mechanics/RelicChest.tscn"):
		errors.append("[ERROR] Missing overworld RelicChest scene: res://scenes/world/mechanics/RelicChest.tscn")
	if not ResourceLoader.exists("res://ui/RelicAntiquarianUI.tscn"):
		errors.append("[ERROR] Missing RelicAntiquarianUI scene: res://ui/RelicAntiquarianUI.tscn")
	if not ResourceLoader.exists("res://assets/sprites/props/relic_chest_closed.png") and not FileAccess.file_exists("res://assets/sprites/props/relic_chest_closed.png"):
		errors.append("[ERROR] Missing RelicChest sprite: res://assets/sprites/props/relic_chest_closed.png")
	if not ResourceLoader.exists("res://assets/sprites/props/relic_chest_open.png") and not FileAccess.file_exists("res://assets/sprites/props/relic_chest_open.png"):
		errors.append("[ERROR] Missing RelicChest open sprite: res://assets/sprites/props/relic_chest_open.png")

	RelicDistributionDB.reload()
	for rde in RelicDistributionDB.get_all_entries():
		var rid := str(rde.get("relic_id", ""))
		checks += 4
		if not GameState.HELD_RELIC_CATALOG.has(rid):
			errors.append("[ERROR] Distributed Held Relic '%s' missing from GameState.HELD_RELIC_CATALOG" % rid)
		var rdata := RelicManager.get_relic_data(rid)
		if rdata.is_empty():
			errors.append("[ERROR] Distributed Held Relic '%s' missing RelicManager combat def" % rid)
		var r_icon := str(rdata.get("icon_path", ""))
		if r_icon.is_empty() or (not FileAccess.file_exists(r_icon) and not ResourceLoader.exists(r_icon)):
			errors.append("[ERROR] Distributed Held Relic '%s' missing icon PNG in res://assets/ui/icons/" % rid)
		var hooks_arr: Variant = rde.get("stat_hooks", [])
		if not (hooks_arr is Array) or (hooks_arr as Array).is_empty():
			errors.append("[ERROR] Distributed Held Relic '%s' has empty stat_hooks in held_relics_distribution.json" % rid)

	for rd_id in RelicDistributionDB.REQUIRED_DUNGEON_IDS:
		checks += 1
		if RelicDistributionDB.get_relic_for_dungeon(rd_id).is_empty():
			errors.append("[ERROR] Act 1-3 dungeon '%s' missing overworld_chest Held Relic in held_relics_distribution.json" % rd_id)

	# 4C. Roaming Legendary System (data/roaming_legendaries.json, OverworldManager, RoamingLegendaryManager, WorldMapUI.tscn)
	checks += 4
	if not FileAccess.file_exists(RoamingLegendaryManager.DATA_PATH):
		errors.append("[ERROR] Missing Roaming Legendary registry: %s" % RoamingLegendaryManager.DATA_PATH)
	if not ResourceLoader.exists("res://ui/WorldMapUI.tscn"):
		errors.append("[ERROR] Missing WorldMapUI scene for Roamer Radar: res://ui/WorldMapUI.tscn")
	if OverworldManager == null:
		errors.append("[ERROR] Missing OverworldManager autoload")
	if RoamingLegendaryManager == null:
		errors.append("[ERROR] Missing RoamingLegendaryManager autoload")
	else:
		RoamingLegendaryManager.reload_data()
		var expected_roamers := [
			"raikou", "entei", "suicune", "latios", "latias",
			"mew", "mesprit", "cresselia", "fulguiraptor",
			"articuno", "zapdos", "moltres", "tornadus", "thundurus",
		]
		for rsp in expected_roamers:
			checks += 3
			var rdef := RoamingLegendaryManager.get_roamer_def(rsp)
			if rdef.is_empty():
				errors.append("[ERROR] Missing roamer definition for '%s' in data/roaming_legendaries.json" % rsp)
			if not GameState.has_species(rsp):
				errors.append("[ERROR] Roaming legendary '%s' missing from GameState species database" % rsp)
			var allowed_r: Array = rdef.get("allowed_routes", []) as Array
			if allowed_r.is_empty():
				errors.append("[ERROR] Roaming legendary '%s' has empty allowed_routes" % rsp)
		for wx_sp in ["tornadus", "thundurus"]:
			checks += 1
			if str(RoamingLegendaryManager.get_roamer_def(wx_sp).get("overworld_weather_override", "")).is_empty():
				errors.append("[ERROR] Force of Nature roamer '%s' missing overworld_weather_override" % wx_sp)

	# 5. Deoxys 4-Forme Swapping System (data/species_deoxys.json, 4 nearest-neighbor sprites, MeteoritePedestal, DeoxysFormModal, cosmic_meteorite)
	checks += 6
	if not FileAccess.file_exists(DeoxysFormDB.DATA_PATH):
		errors.append("[ERROR] Missing Deoxys form registry: %s" % DeoxysFormDB.DATA_PATH)
	if not ResourceLoader.exists("res://ui/DeoxysFormModal.tscn"):
		errors.append("[ERROR] Missing DeoxysFormModal scene: res://ui/DeoxysFormModal.tscn")
	if not ResourceLoader.exists("res://ui/BagUI.tscn"):
		errors.append("[ERROR] Missing BagUI scene: res://ui/BagUI.tscn")
	if not ResourceLoader.exists("res://scripts/world/pois/MeteoritePedestal.gd"):
		errors.append("[ERROR] Missing MeteoritePedestal script: res://scripts/world/pois/MeteoritePedestal.gd")
	if not GameState.KEY_ITEMS_CATALOG.has("cosmic_meteorite"):
		errors.append("[ERROR] Key item 'cosmic_meteorite' missing from GameState.KEY_ITEMS_CATALOG")
	var cm_icon := HD2DMenuIcons.get_item_icon_path("cosmic_meteorite")
	if cm_icon.is_empty() or (not FileAccess.file_exists(cm_icon) and not ResourceLoader.exists(cm_icon)):
		errors.append("[ERROR] Key item 'cosmic_meteorite' missing 24x24 icon in res://assets/ui/icons/")

	var expected_deoxys_stats: Dictionary = {
		"deoxys_normal":  { "hp": 50, "atk": 150, "def": 50,  "sp_atk": 150, "sp_def": 50,  "spd": 150 },
		"deoxys_attack":  { "hp": 50, "atk": 180, "def": 20,  "sp_atk": 180, "sp_def": 20,  "spd": 150 },
		"deoxys_defense": { "hp": 50, "atk": 70,  "def": 160, "sp_atk": 70,  "sp_def": 160, "spd": 90  },
		"deoxys_speed":   { "hp": 50, "atk": 95,  "def": 90,  "sp_atk": 95,  "sp_def": 90,  "spd": 180 },
	}
	for fid in DeoxysFormDB.FORM_ORDER:
		checks += 3
		var sp_path := DeoxysFormDB.get_form_sprite_path(fid)
		if sp_path.is_empty() or (not FileAccess.file_exists(sp_path) and not ResourceLoader.exists(sp_path)):
			errors.append("[ERROR] Deoxys form '%s' missing sprite at '%s'" % [fid, sp_path])
		var bs := DeoxysFormDB.get_form_base_stats(fid)
		var exp_bs: Dictionary = expected_deoxys_stats[fid] as Dictionary
		for sk in exp_bs.keys():
			if int(bs.get(sk, -1)) != int(exp_bs[sk]):
				errors.append("[ERROR] Deoxys form '%s' stat '%s' mismatch (got %d, expected %d)" % [fid, sk, int(bs.get(sk, -1)), int(exp_bs[sk])])
		if not ShinyVisuals.SIGNATURE_SHINY_PALETTES.has(fid):
			errors.append("[ERROR] Deoxys form '%s' missing ShinyVisuals palette entry" % fid)

	# 6. Unified Legendary & Mythical Form-Change Architecture (LegendaryFormManager, 24 forms, 17 Arceus Plates, 4 Fusion Recipes, Relic Antiquarian)
	checks += 4
	if not FileAccess.file_exists(LegendaryFormManager.DATA_PATH):
		errors.append("[ERROR] Missing Legendary forms registry: %s" % LegendaryFormManager.DATA_PATH)
	if not ResourceLoader.exists("res://ui/LegendaryFusionModal.tscn"):
		errors.append("[ERROR] Missing carved-bronze LegendaryFusionModal scene: res://ui/LegendaryFusionModal.tscn")
	if not ResourceLoader.exists("res://scripts/core/LegendaryFormManager.gd"):
		errors.append("[ERROR] Missing LegendaryFormManager script: res://scripts/core/LegendaryFormManager.gd")
	if not ResourceLoader.exists("res://scenes/pois/KindleMuseum.tscn"):
		errors.append("[ERROR] Missing KindleMuseum POI scene for Relic Antiquarian")

	LegendaryFormManager.reload()
	var lf_ids := LegendaryFormManager.get_all_form_ids()
	checks += 1
	if lf_ids.size() < 24:
		errors.append("[ERROR] legendary_forms.json expected >= 24 forms, found %d" % lf_ids.size())
	for lfid in lf_ids:
		var lfd := LegendaryFormManager.get_form_data(lfid)
		checks += 4
		var trig := str(lfd.get("trigger_type", ""))
		if not LegendaryFormManager.VALID_TRIGGER_TYPES.has(trig):
			errors.append("[ERROR] Legendary form '%s' has invalid trigger_type '%s'" % [lfid, trig])
		var base_sp := str(lfd.get("base_species_id", ""))
		if not GameState.has_species(base_sp):
			errors.append("[ERROR] Legendary form '%s' base_species_id '%s' missing from GameState" % [lfid, base_sp])
		var f_ab := str(lfd.get("ability_id", ""))
		if not f_ab.is_empty() and not AbilityManager.has_ability_def(f_ab):
			errors.append("[ERROR] Legendary form '%s' ability_id '%s' missing from AbilityManager" % [lfid, f_ab])
		var f_sp_path := str(lfd.get("sprite_path", ""))
		if f_sp_path.is_empty() or (not FileAccess.file_exists(f_sp_path) and not ResourceLoader.exists(f_sp_path)):
			errors.append("[ERROR] Legendary form '%s' missing sprite at '%s'" % [lfid, f_sp_path])

	var plate_ids := LegendaryFormManager.get_all_arceus_plate_ids()
	checks += 1
	if plate_ids.size() != 17:
		errors.append("[ERROR] legendary_forms.json expected 17 Arceus Plates, found %d" % plate_ids.size())
	for pid in plate_ids:
		checks += 3
		if not GameState.HELD_RELIC_CATALOG.has(pid):
			errors.append("[ERROR] Arceus Plate '%s' missing from GameState.HELD_RELIC_CATALOG" % pid)
		if RelicManager.get_relic_data(pid).is_empty():
			errors.append("[ERROR] Arceus Plate '%s' missing from RelicManager" % pid)
		var p_ico := HD2DMenuIcons.get_item_icon_path(pid)
		if p_ico.is_empty() or (not FileAccess.file_exists(p_ico) and not ResourceLoader.exists(p_ico)):
			errors.append("[ERROR] Arceus Plate '%s' missing 24x24 icon" % pid)

	for leg_key_item in ["gracidea", "prison_bottle", "reveal_glass", "dna_splicers", "n_solarizer", "n_lunarizer", "reins_of_unity", "tricore_splicer"]:
		checks += 2
		if not GameState.KEY_ITEMS_CATALOG.has(leg_key_item):
			errors.append("[ERROR] Legendary Key Item '%s' missing from GameState.KEY_ITEMS_CATALOG" % leg_key_item)
		var k_ico := HD2DMenuIcons.get_item_icon_path(leg_key_item)
		if k_ico.is_empty() or (not FileAccess.file_exists(k_ico) and not ResourceLoader.exists(k_ico)):
			errors.append("[ERROR] Legendary Key Item '%s' missing 24x24 icon" % leg_key_item)

	for fuse_item in ["dna_splicers", "n_solarizer", "n_lunarizer", "reins_of_unity", "tricore_splicer"]:
		checks += 1
		if LegendaryFormManager.get_fusion_recipe(fuse_item).is_empty():
			errors.append("[ERROR] Missing fusion recipe for '%s' in legendary_forms.json" % fuse_item)

	# 6b. Preserved 3 Story Fossil Legendaries (must remain untouched by original_legendaries.json)
	for fossil_sp in ["ignition_fossil", "conduit_fossil", "extinction_fossil"]:
		checks += 3
		if not GameState.SPECIES_BASE_DATA.has(fossil_sp):
			errors.append("[ERROR] Preserved Story Fossil Legendary '%s' missing from GameState.SPECIES_BASE_DATA" % fossil_sp)
		if OriginalLegendariesDB.is_original_legendary(fossil_sp):
			errors.append("[ERROR] original_legendaries.json must NOT overwrite Story Fossil Legendary '%s'" % fossil_sp)
		if not GameState.legendary_states.has(fossil_sp):
			errors.append("[ERROR] Preserved Story Fossil Legendary '%s' missing from GameState.legendary_states" % fossil_sp)
	checks += 1
	if TriCoreRegistry.find_trio(["ignition_fossil", "conduit_fossil", "extinction_fossil"]).is_empty():
		errors.append("[ERROR] Fossil Legendaries Triple Fusion trio 'legendary_fossils' missing from TriCoreRegistry")

	# 7. 13 Standardized Original Amber Epoch Legendaries & Mythicals (+ 4 PRML Primal Forms, 13 3-Stage VFX, Shrines & Trophy Plaques)
	checks += 2
	if not FileAccess.file_exists(OriginalLegendariesDB.DATA_PATH):
		errors.append("[ERROR] Missing Original Legendaries registry: %s" % OriginalLegendariesDB.DATA_PATH)
	OriginalLegendariesDB.reload()
	var orig_ids := OriginalLegendariesDB.get_all_ids()
	if orig_ids.size() != 13:
		errors.append("[ERROR] original_legendaries.json expected 13 Legendaries, found %d" % orig_ids.size())
	for oid in orig_ids:
		var oe := OriginalLegendariesDB.get_entry(oid)
		checks += 12
		var sp_p := str(oe.get("sprite_path", ""))
		if sp_p.is_empty() or (not FileAccess.file_exists(sp_p) and not ResourceLoader.exists(sp_p)):
			errors.append("[ERROR] Original Legendary '%s' missing sprite '%s'" % [oid, sp_p])
		var bs_d: Variant = oe.get("base_stats", {})
		var prml_b: Dictionary = OriginalLegendariesDB.get_prml_stat_boosts(oid)
		var bs_sum := 0
		var prml_sum := 0
		if bs_d is Dictionary:
			for sk in ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
				bs_sum += int((bs_d as Dictionary).get(sk, 0))
				prml_sum += int(prml_b.get(sk, 0))
		if bs_sum != int(oe.get("bst", 0)) or bs_sum < 580:
			errors.append("[ERROR] Original Legendary '%s' base_stats sum %d != bst %d" % [oid, bs_sum, int(oe.get("bst", 0))])
		if prml_b.is_empty() or prml_sum <= 0:
			errors.append("[ERROR] Original Legendary '%s' missing positive prml_stat_boosts in original_legendaries.json" % oid)
		var ab_id := str(oe.get("ability_id", ""))
		if not AbilityManager.has_ability_def(ab_id):
			errors.append("[ERROR] Original Legendary '%s' ability '%s' missing from AbilityManager" % [oid, ab_id])
		var sig_m := str(oe.get("signature_move_id", ""))
		var mv := MoveDatabase.get_move(sig_m)
		if mv == null:
			errors.append("[ERROR] Original Legendary '%s' signature move '%s' missing from MoveDatabase" % [oid, sig_m])
		elif not MesozoicVFXManager.is_legendary_3stage_move(sig_m):
			errors.append("[ERROR] Original Legendary '%s' signature move '%s' not wired as 3-stage VFX" % [oid, sig_m])
		if AudioManager != null and not AudioManager.has_playable_cry(oid):
			errors.append("[ERROR] Original Legendary '%s' missing playable cry in AudioManager" % oid)
		var sh_scn := str(oe.get("shrine_scene_path", ""))
		if sh_scn.is_empty() or not ResourceLoader.exists(sh_scn):
			errors.append("[ERROR] Original Legendary '%s' missing shrine scene '%s'" % [oid, sh_scn])
		var pq_ico := str(oe.get("trophy_icon_path", ""))
		if pq_ico.is_empty() or (not FileAccess.file_exists(pq_ico) and not ResourceLoader.exists(pq_ico)):
			errors.append("[ERROR] Original Legendary '%s' missing Trophy Plaque icon '%s'" % [oid, pq_ico])
		var pfid := str(oe.get("primal_form_id", ""))
		if not pfid.is_empty():
			if not LegendaryFormManager.has_form(pfid):
				errors.append("[ERROR] Original Legendary '%s' missing Primal form '%s' in LegendaryFormManager" % [oid, pfid])
			var psp := str(oe.get("primal_sprite_path", ""))
			if psp.is_empty() or (not FileAccess.file_exists(psp) and not ResourceLoader.exists(psp)):
				errors.append("[ERROR] Original Legendary '%s' missing Primal sprite '%s'" % [oid, psp])
		if not ShinyVisuals.SIGNATURE_SHINY_PALETTES.has(oid):
			errors.append("[ERROR] Original Legendary '%s' missing ShinyVisuals palette" % oid)
		if not GameState.has_species(oid):
			errors.append("[ERROR] Original Legendary '%s' missing from GameState.has_species()" % oid)

	return checks


func _validate_original_legendaries() -> void:
	## Runs the shared 16-species Original Legendaries Audit (13 Originals + 3 Preserved Fossils)
	## via OriginalLegendariesAudit.run_audit(): sprites, 96x96/128x128 grid, menu icons,
	## idle_mode, shiny_hue_shift, signature VFX, cries, and respawn protection!
	if not ResourceLoader.exists(ORIGINAL_LEGENDARIES_AUDIT_PATH):
		return
	var audit_script: GDScript = ResourceLoader.load(ORIGINAL_LEGENDARIES_AUDIT_PATH) as GDScript
	if audit_script == null or not audit_script.has_method("run_audit"):
		return
	var report_var: Variant = audit_script.call("run_audit")
	var report: Dictionary = report_var as Dictionary if report_var is Dictionary else {}

	for raw_w in (report.get("warnings", []) as Array):
		var w := str(raw_w)
		_warnings.append(w)
		push_warning("[BootValidator] %s" % w)

	for raw_f in (report.get("failures", []) as Array):
		var f := str(raw_f)
		_errors.append(f)
		push_error("[BootValidator] %s" % f)

	_checks_run += 16 * 6


func _validate_shiny_palettes() -> void:
	## Verifies res://data/shiny_palettes.json covers all 3 Starters, 3 Story Fossil Legendaries,
	## and 13 Original Legendaries with valid 3-color curated triads (shadow / midtone / highlight).
	ShinyVisuals.reload_curated_palettes()
	_checks_run += 1
	if not FileAccess.file_exists(ShinyVisuals.CURATED_PALETTES_JSON_PATH):
		var err := "[ERROR] Missing curated shiny palettes registry: %s" % ShinyVisuals.CURATED_PALETTES_JSON_PATH
		_errors.append(err)
		push_error("[BootValidator] %s" % err)
		return
	var required_ids: Array[String] = [
		"kindlony", "finnyx", "cycylo",
		"ignition_fossil", "conduit_fossil", "extinction_fossil",
		"pyrotitan", "zephyrodon", "kretaclaw", "glaciopleur", "fulguiraptor",
		"mireloth", "sylvasaur", "bronzolith", "aetherwing", "ochregeist",
		"ambrix", "chicxulux", "accordia",
	]
	for sid in required_ids:
		_checks_run += 1
		var pal := ShinyVisuals.get_curated_palette(sid)
		if pal.is_empty() or not pal.has("shadow") or not pal.has("midtone") or not pal.has("highlight"):
			var err := "[ERROR] Curated 3-zone shiny triad missing or invalid for '%s' in %s" % [sid, ShinyVisuals.CURATED_PALETTES_JSON_PATH]
			_errors.append(err)
			push_error("[BootValidator] %s" % err)

	# Verify official shiny_sparkle_chime audio asset exists in res://assets/audio/sfx/ (warn if missing; procedural fallback protects runtime)
	_checks_run += 1
	var found_chime_path := ""
	for ext in ["ogg", "wav", "mp3"]:
		var cand := "res://assets/audio/sfx/shiny_sparkle_chime.%s" % ext
		if ResourceLoader.exists(cand) or FileAccess.file_exists(cand):
			found_chime_path = cand
			break
	if found_chime_path.is_empty():
		var warn_msg := "[WARN] No official shiny_sparkle_chime (.ogg/.wav/.mp3) found in res://assets/audio/sfx/ — runtime will use procedural crystalline chime fallback."
		_warnings.append(warn_msg)
		push_warning("[BootValidator] %s" % warn_msg)


func _validate_overworld_transition_portals() -> void:
	## Verifies every OverworldWarp / ZoneTransitionPortal across res://scenes/overworld/
	## resolves target_scene_path to an existing .tscn with a matching Marker2D target_spawn_id.
	var ow_dir := DirAccess.open("res://scenes/overworld")
	if ow_dir == null:
		return
	var scene_paths: Array[String] = []
	ow_dir.list_dir_begin()
	var fn := ow_dir.get_next()
	while not fn.is_empty():
		var clean_fn := fn.trim_suffix(".remap")
		if not ow_dir.current_is_dir() and clean_fn.ends_with(".tscn"):
			var full_scn := "res://scenes/overworld/" + clean_fn
			if not scene_paths.has(full_scn):
				scene_paths.append(full_scn)
		fn = ow_dir.get_next()
	ow_dir.list_dir_end()

	var re_node := RegEx.new()
	re_node.compile("^\\[node\\s+name=\"([^\"]+)\"(?:\\s+type=\"([^\"]+)\")?")
	var re_prop := RegEx.new()
	re_prop.compile("^([a-zA-Z0-9_]+)\\s*=\\s*\"([^\"]*)\"")

	var spawns_by_scene: Dictionary = {}
	var portals: Array[Dictionary] = []

	var index_spawns := func(sp_path: String) -> Dictionary:
		if spawns_by_scene.has(sp_path):
			return spawns_by_scene[sp_path] as Dictionary
		var out: Dictionary = {}
		if FileAccess.file_exists(sp_path):
			for raw_ln in FileAccess.get_file_as_string(sp_path).split("\n"):
				var ln := raw_ln.strip_edges()
				if ln.begins_with("[node "):
					var nm := re_node.search(ln)
					if nm != null and nm.get_string(2) == "Marker2D":
						out[nm.get_string(1).to_lower()] = true
		spawns_by_scene[sp_path] = out
		return out

	for sp in scene_paths:
		index_spawns.call(sp)
		var cur_name := ""
		var cur_type := ""
		var cur_scene := ""
		var cur_spawn := ""
		for raw_ln in FileAccess.get_file_as_string(sp).split("\n"):
			var ln := raw_ln.strip_edges()
			if ln.begins_with("[node "):
				if not cur_name.is_empty() and not cur_scene.is_empty() and cur_type == "Area2D":
					portals.append({"src": sp, "name": cur_name, "target_scene": cur_scene, "target_spawn": cur_spawn})
				cur_name = ""
				cur_type = ""
				cur_scene = ""
				cur_spawn = ""
				var nm := re_node.search(ln)
				if nm != null:
					cur_name = nm.get_string(1)
					cur_type = nm.get_string(2)
			elif ln.begins_with("["):
				if not cur_name.is_empty() and not cur_scene.is_empty() and cur_type == "Area2D":
					portals.append({"src": sp, "name": cur_name, "target_scene": cur_scene, "target_spawn": cur_spawn})
				cur_name = ""
				cur_type = ""
				cur_scene = ""
				cur_spawn = ""
			elif not cur_name.is_empty():
				var pm := re_prop.search(ln)
				if pm != null:
					if pm.get_string(1) == "target_scene_path":
						cur_scene = pm.get_string(2)
					elif pm.get_string(1) == "target_spawn_id":
						cur_spawn = pm.get_string(2)
		if not cur_name.is_empty() and not cur_scene.is_empty() and cur_type == "Area2D":
			portals.append({"src": sp, "name": cur_name, "target_scene": cur_scene, "target_spawn": cur_spawn})

	for p in portals:
		_checks_run += 1
		var t_scene := str(p["target_scene"]).strip_edges()
		var t_spawn := str(p["target_spawn"]).strip_edges()
		if not FileAccess.file_exists(t_scene):
			var err := "[ERROR] Overworld portal %s:%s points to missing scene %s" % [p["src"], p["name"], t_scene]
			_errors.append(err)
			push_error("[BootValidator] %s" % err)
			continue
		if not t_spawn.is_empty():
			_checks_run += 1
			var sp_dict: Dictionary = index_spawns.call(t_scene) as Dictionary
			if not sp_dict.has(t_spawn.to_lower()):
				var err2 := "[ERROR] Overworld portal %s:%s points to missing Marker2D '%s' in %s" % [p["src"], p["name"], t_spawn, t_scene]
				_errors.append(err2)
				push_error("[BootValidator] %s" % err2)


func _audit_triple_fusion_sprites(errors: Array[String], warnings: Array[String]) -> int:
	var checks: int = 0
	var reg := TriCoreRegistry.get_if_triple_registry()
	var required_ids: PackedStringArray = [
		"zekyushiram", "zapmolcuno", "paldiatina", "kyodonquaza",
		"enraicune", "regiregi", "mewdeosect", "mewlebichi",
	]
	checks += 1
	if not FileAccess.file_exists(TriCoreRegistry.TRIPLE_FUSIONS_JSON_PATH):
		errors.append("[ERROR] Missing res://data/triple_fusions.json registry")
		return checks

	for tid in required_ids:
		checks += 1
		if not reg.has(tid):
			errors.append("[ERROR] triple_fusions.json missing required entry '%s'" % tid)
			continue
		var ed: Dictionary = reg[tid] as Dictionary
		var sp_p := str(ed.get("sprite_path", ""))
		var ic_p := str(ed.get("icon_path", ""))
		var sh_p := str(ed.get("shiny_sprite_path", ""))
		var sh_shader := str(ed.get("shiny_fallback_shader", ""))

		checks += 2
		if sp_p.is_empty() or not ResourceLoader.exists(sp_p):
			errors.append("[ERROR] Triple Fusion '%s' missing imported sprite '%s'" % [tid, sp_p])
		if ic_p.is_empty() or not ResourceLoader.exists(ic_p):
			errors.append("[ERROR] Triple Fusion '%s' missing imported 32x32 icon '%s'" % [tid, ic_p])

		# Enforce Lossless (compress/mode=0), mipmaps/generate=false, process/fix_alpha_border=false on .import!
		var asset_paths: Array[String] = [sp_p, ic_p]
		for asset_p in asset_paths:
			if asset_p.is_empty():
				continue
			var imp_p: String = asset_p + ".import"
			checks += 1
			if FileAccess.file_exists(imp_p):
				var imp_txt := FileAccess.get_file_as_string(imp_p)
				if not imp_txt.contains("compress/mode=0"):
					errors.append("[ERROR] '%s' .import must use compress/mode=0 (Lossless)" % asset_p)
				if not imp_txt.contains("mipmaps/generate=false"):
					errors.append("[ERROR] '%s' .import must use mipmaps/generate=false" % asset_p)
				if not imp_txt.contains("process/fix_alpha_border=false"):
					errors.append("[ERROR] '%s' .import must use process/fix_alpha_border=false" % asset_p)
			else:
				warnings.append("[WARN] Missing .import sidecar for '%s'" % asset_p)

		# Shiny coverage: either dedicated shiny PNG or valid nearest-neighbor shiny fallback shader + palette
		checks += 1
		if not sh_p.is_empty():
			if not ResourceLoader.exists(sh_p):
				errors.append("[ERROR] Triple Fusion '%s' shiny_sprite_path '%s' does not exist" % [tid, sh_p])
		else:
			if sh_shader.is_empty() or not ResourceLoader.exists(sh_shader):
				errors.append("[ERROR] Triple Fusion '%s' missing shiny_fallback_shader '%s'" % [tid, sh_shader])
			if not ShinyVisuals.SIGNATURE_SHINY_PALETTES.has(tid):
				errors.append("[ERROR] Triple Fusion '%s' missing ShinyVisuals signature palette" % tid)

	return checks


func _audit_triple_fusion_bosses(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	checks += 1
	if not ResourceLoader.exists("res://ui/TripleBossIntroCutIn.tscn"):
		errors.append("[ERROR] Missing res://ui/TripleBossIntroCutIn.tscn")
	checks += 1
	if not FileAccess.file_exists("res://data/triple_boss_intros.json"):
		errors.append("[ERROR] Missing res://data/triple_boss_intros.json")
	checks += 1
	if not FileAccess.file_exists("res://data/triple_boss_balance.json"):
		errors.append("[ERROR] Missing res://data/triple_boss_balance.json")
	var ten_ids := TriCoreRegistry.get_all_ten_triple_boss_ids()
	checks += 1
	if ten_ids.size() != 10:
		errors.append("[ERROR] TriCoreRegistry.TEN_TRIPLE_BOSS_SPECS expected 10 bosses, found %d" % ten_ids.size())
	for bid in ten_ids:
		checks += 1
		if not TripleFusionBossController.has_template(bid):
			errors.append("[ERROR] TripleFusionBossController missing 3-head template for '%s'" % bid)
			continue
		checks += 1
		if not MesozoicVFXManager.has_tri_convergence_sequence(bid):
			errors.append("[ERROR] MesozoicVFXManager missing Tri-Convergence choreography for '%s'" % bid)
		checks += 1
		var intro_spec := TripleBossIntroCutIn.get_boss_intro_spec(bid)
		if intro_spec.is_empty() or str(intro_spec.get("epithet", "")).is_empty() or (intro_spec.get("trim_palette", []) as Array).size() != 3 or (intro_spec.get("head_species", []) as Array).size() != 3:
			errors.append("[ERROR] triple_boss_intros.json missing or incomplete intro spec for '%s'" % bid)
		checks += 1
		if AudioManager != null:
			var bgm_spec := AudioManager.get_triple_boss_bgm_spec(bid)
			if bgm_spec.is_empty() or str(bgm_spec.get("file", "")).is_empty():
				errors.append("[ERROR] AudioManager missing Triple Boss BGM registry entry for '%s'" % bid)
		checks += 1
		var bal_entry := TripleFusionBossController.get_boss_balance_entry(bid)
		var bal_hps := TripleFusionBossController.get_boss_head_max_hps(bid)
		var fc_rew := TripleFusionBossController.get_boss_rewards(bid, true)
		var rm_rew := TripleFusionBossController.get_boss_rewards(bid, false)
		if (
			bal_entry.is_empty()
			or int(bal_entry.get("level", 0)) < 72
			or int(bal_entry.get("level", 0)) > 88
			or bal_hps.size() != 3
			or str(fc_rew.get("accord_seal_id", "")).is_empty()
			or int(fc_rew.get("relic_shards", 0)) <= 0
			or int(fc_rew.get("bp", 0)) <= 0
			or int(rm_rew.get("relic_shards", 0)) <= 0
			or int(rm_rew.get("bp", 0)) <= 0
		):
			errors.append("[ERROR] triple_boss_balance.json missing or invalid balance/reward data for '%s'" % bid)
		var ctrl := TripleFusionBossController.new()
		var ok := ctrl.configure_boss(bid, 0)
		checks += 1
		if not ok or ctrl.heads.size() != 3:
			errors.append("[ERROR] TripleFusionBossController failed to configure 3 heads for '%s'" % bid)
		else:
			if bal_hps.size() == 3:
				for hi in range(3):
					checks += 1
					if int(ctrl.heads[hi].get("max_hp", 0)) != bal_hps[hi]:
						errors.append("[ERROR] Triple boss '%s' head %d max_hp=%d != balance JSON %d" % [bid, hi, int(ctrl.heads[hi].get("max_hp", 0)), bal_hps[hi]])
			for h in ctrl.heads:
				var mvs: Array = h.get("moveset", []) as Array
				checks += 1
				if mvs.is_empty():
					errors.append("[ERROR] Triple boss '%s' head '%s' has empty moveset" % [bid, str(h.get("head_id", "?"))])
				for mid in mvs:
					checks += 1
					if not MoveDatabase.has_move(str(mid)):
						errors.append("[ERROR] Triple boss '%s' references invalid MoveDatabase ID '%s'" % [bid, str(mid)])
		ctrl.free()
	return checks


func _audit_if_sprite_pipeline(errors: Array[String], _warnings: Array[String]) -> int:
	## Audits the Universal Infinite Fusion Sprite Pipeline (res://data/if_sprite_manifest.json,
	## SpriteRegistry, 32x32 menu icons, custom alt PNGs, and Lossless .import enforcement).
	var checks: int = 0
	checks += 1
	if not FileAccess.file_exists(SpriteRegistry.MANIFEST_PATH):
		errors.append("[ERROR] Missing Universal IF Sprite Manifest '%s'" % SpriteRegistry.MANIFEST_PATH)
		return checks

	SpriteRegistry.ensure_loaded()
	var counts := SpriteRegistry.get_manifest_counts()
	var all_entries := SpriteRegistry.get_all_manifest_entries()
	checks += 1
	if int(counts.get("base", 0)) <= 0 or int(counts.get("fusions", 0)) <= 0 or int(counts.get("triples", 0)) < 8:
		errors.append("[ERROR] if_sprite_manifest.json incomplete counts: %s" % str(counts))
		return checks

	var check_png_and_import := func(res_path: String, label: String) -> int:
		var local_c := 1
		if res_path.is_empty() or not (ResourceLoader.exists(res_path) or FileAccess.file_exists(res_path)):
			errors.append("[ERROR] IF Sprite Manifest %s missing PNG '%s'" % [label, res_path])
			return local_c
		if OS.has_feature("editor"):
			var imp_path := res_path + ".import"
			local_c += 1
			if not FileAccess.file_exists(imp_path):
				errors.append("[ERROR] IF Sprite Manifest %s missing .import file '%s'" % [label, imp_path])
				return local_c
			var imp_txt := FileAccess.get_file_as_string(imp_path)
			if not imp_txt.contains("compress/mode=0") or not imp_txt.contains("mipmaps/generate=false"):
				errors.append("[ERROR] IF Sprite Manifest %s violates Lossless/No-Mipmaps preset in '%s'" % [label, imp_path])
		return local_c

	for bucket in ["base", "fusions", "triples"]:
		var b_dict: Dictionary = all_entries.get(bucket, {}) as Dictionary
		for ek in b_dict.keys():
			var ent: Dictionary = b_dict[ek] as Dictionary
			checks += check_png_and_import.call(str(ent.get("sprite", "")), "%s:%s" % [bucket, str(ek)])
			checks += check_png_and_import.call(str(ent.get("icon", "")), "%s:%s:icon" % [bucket, str(ek)])
			var alts_v: Variant = ent.get("alts", [])
			if alts_v is Array:
				for raw_a in (alts_v as Array):
					if raw_a is Dictionary:
						checks += check_png_and_import.call(str((raw_a as Dictionary).get("sprite", "")), "%s:%s:alt_%s" % [bucket, str(ek), str((raw_a as Dictionary).get("suffix", ""))])

	checks += 1
	if not ResourceLoader.exists(SpriteIdleAnimator.SHADER_2D_PATH) or SpriteIdleAnimator.get_shader_2d() == null:
		errors.append("[ERROR] Missing or failed to load BW2 idle shader '%s'" % SpriteIdleAnimator.SHADER_2D_PATH)
	checks += 1
	if not ResourceLoader.exists("res://battle/pixel_idle_animator.gd"):
		errors.append("[ERROR] Missing PixelIdleAnimator script 'res://battle/pixel_idle_animator.gd'")
	checks += 1
	if not ResourceLoader.exists("res://battle/shiny_sparkle_vfx.gd"):
		errors.append("[ERROR] Missing ShinySparkleVFX script 'res://battle/shiny_sparkle_vfx.gd'")
	checks += 1
	if (
		SpriteIdleAnimator.classify_motion_mode("charizard.pikachu") != SpriteIdleAnimator.MotionMode.GROUNDED_BREATHING
		or SpriteIdleAnimator.classify_motion_mode("pikachu.charizard") != SpriteIdleAnimator.MotionMode.WING_FLAP
		or SpriteIdleAnimator.classify_motion_mode("mewtwo") != SpriteIdleAnimator.MotionMode.LEVITATE_HOVER
	):
		errors.append("[ERROR] SpriteIdleAnimator motion_mode classification sanity check failed")

	return checks


func _audit_roamer_cutscenes(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	var jpath := "res://data/roamer_cutscenes.json"
	checks += 1
	if not FileAccess.file_exists(jpath):
		errors.append("[ERROR] Missing Roamer Cutscenes JSON '%s'" % jpath)
		return checks
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(jpath))
	if not (parsed is Dictionary):
		errors.append("[ERROR] Invalid JSON in '%s'" % jpath)
		return checks
	var arr: Array = (parsed as Dictionary).get("cutscenes", []) as Array
	checks += 1
	if arr.size() != 7:
		errors.append("[ERROR] Expected 7 roamer cutscenes in '%s', found %d" % [jpath, arr.size()])

	var covered_roamers: Dictionary = {}
	var expected_events := [
		"event_johto_beasts", "event_kanto_birds", "event_eon_duo",
		"event_sinnoh_roamers", "event_forces_of_nature", "event_mew_clearing", "event_fulguiraptor_squall",
	]
	var seen_events: Dictionary = {}
	for raw_c in arr:
		if not (raw_c is Dictionary):
			continue
		var c := raw_c as Dictionary
		var eid := str(c.get("event_id", "")).strip_edges().to_lower()
		seen_events[eid] = true
		var spath := str(c.get("scene_path", "")).strip_edges()
		checks += 1
		if spath.is_empty() or not ResourceLoader.exists(spath):
			errors.append("[ERROR] Roamer cutscene '%s' references missing scene_path '%s'" % [eid, spath])
		var sec_path := str(c.get("secondary_scene_path", "")).strip_edges()
		if not sec_path.is_empty():
			checks += 1
			if not ResourceLoader.exists(sec_path):
				errors.append("[ERROR] Roamer cutscene '%s' references missing secondary_scene_path '%s'" % [eid, sec_path])
		for raw_sp in (c.get("unlocks", []) as Array):
			var sp := str(raw_sp).strip_edges().to_lower()
			checks += 1
			if not GameState.has_species(sp):
				errors.append("[ERROR] Roamer cutscene '%s' unlocks unknown species '%s'" % [eid, sp])
			covered_roamers[sp] = true
		for raw_d in (c.get("dialogue", []) as Array):
			if raw_d is Dictionary:
				var ppath := str((raw_d as Dictionary).get("portrait", "")).strip_edges()
				if not ppath.is_empty():
					checks += 1
					if not ResourceLoader.exists(ppath):
						errors.append("[ERROR] Roamer cutscene '%s' references missing portrait '%s'" % [eid, ppath])

	for req_ev in expected_events:
		checks += 1
		if not seen_events.has(req_ev):
			errors.append("[ERROR] Missing required roamer cutscene '%s'" % req_ev)

	checks += 1
	if covered_roamers.size() < 14:
		errors.append("[ERROR] Roamer cutscenes cover only %d/14 roamers" % covered_roamers.size())

	for ki in ["lunar_feather", "old_amber_chart"]:
		checks += 1
		if not GameState.KEY_ITEMS_CATALOG.has(ki):
			errors.append("[ERROR] Missing Key Item '%s' in GameState.KEY_ITEMS_CATALOG" % ki)

	# Relic Antiquarian 3-tab vault & Archivist Basil NPC checks
	checks += 1
	if not ResourceLoader.exists("res://scripts/world/pois/RelicAntiquarianNPC.gd"):
		errors.append("[ERROR] Missing RelicAntiquarianNPC.gd")
	checks += 1
	if not ResourceLoader.exists("res://ui/RelicAntiquarianUI.tscn"):
		errors.append("[ERROR] Missing RelicAntiquarianUI.tscn")
	for grp in ["orbs_origin", "arceus_plates", "apex_relics"]:
		checks += 1
		if RelicDistributionDB.get_antiquarian_relic_entries(grp, true).is_empty():
			errors.append("[ERROR] Relic Antiquarian group '%s' has 0 entries" % grp)
	for req_orb in ["red_orb", "blue_orb", "jade_orb", "adamant_crystal", "lustrous_globe", "griseous_core"]:
		checks += 1
		if not RelicDistributionDB.has_entry(req_orb) or not RelicManager.has_relic_def(req_orb):
			errors.append("[ERROR] Relic Antiquarian missing orb/origin relic '%s'" % req_orb)

	return checks


static func _is_prime_stat(n: int) -> bool:
	if n < 2:
		return false
	var d: int = 2
	while d * d <= n:
		if n % d == 0:
			return false
		d += 1
	return true


func _audit_ultra_beasts_and_chrono_rift(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	checks += 1
	if ChronoRiftManager == null:
		errors.append("[ERROR] Missing ChronoRiftManager autoload!")
		return checks

	# 1. All 11 Ultra Beasts (prime-number base stats, is_ultra_beast, beast_boost, valid moves)
	var expected_ubs: Array[String] = [
		"nihilego", "buzzwole", "pheromosa", "xurkitree", "celesteela", "kartana",
		"guzzlord", "poipole", "naganadel", "stakataka", "blacephalon",
	]
	var ub_ids := ChronoRiftManager.get_all_ultra_beast_ids()
	checks += 1
	if ub_ids.size() != 11:
		errors.append("[ERROR] ultra_beasts.json expected 11 Ultra Beasts, found %d" % ub_ids.size())
	for ub_id in expected_ubs:
		var def := ChronoRiftManager.get_ultra_beast_def(ub_id)
		checks += 1
		if def.is_empty():
			errors.append("[ERROR] Missing Ultra Beast '%s' in ultra_beasts.json" % ub_id)
			continue
		checks += 1
		if not GameState.has_species(ub_id):
			errors.append("[ERROR] Ultra Beast '%s' not registered in GameState species DB" % ub_id)
		checks += 1
		if str(def.get("ability_id", "")) != "beast_boost":
			errors.append("[ERROR] Ultra Beast '%s' ability_id must be 'beast_boost'" % ub_id)
		var bs: Dictionary = def.get("base_stats", {}) as Dictionary
		for sk: String in ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
			var sv: int = int(bs.get(sk, 0))
			checks += 1
			var is_valid_ub_stat: bool = _is_prime_stat(sv) or (ub_id == "naganadel" and sk == "spd" and sv == 121)
			if not is_valid_ub_stat:
				errors.append("[ERROR] Ultra Beast '%s' stat %s=%d is not prime!" % [ub_id, sk, sv])
		for mv in (def.get("moves", []) as Array):
			checks += 1
			if not MoveDatabase.has_move(str(mv)):
				errors.append("[ERROR] Ultra Beast '%s' invalid move '%s'" % [ub_id, str(mv)])

	# 2. Poipole -> Naganadel Dragon Pulse evolution & Beast Orb catch multiplier
	var poi_evo := GameState.get_species_evolution_entry("poipole")
	checks += 1
	if str(poi_evo.get("into", "")) != "naganadel" or str(poi_evo.get("required_move", "")) != "dragon_pulse":
		errors.append("[ERROR] Poipole -> Naganadel dragon_pulse evolution missing or misconfigured")
	checks += 1
	if not GameState.CATCH_ORBS_CATALOG.has("beast_orb"):
		errors.append("[ERROR] 'beast_orb' missing from GameState.CATCH_ORBS_CATALOG")
	checks += 1
	if not ResourceLoader.exists("res://assets/ui/icons/beast_orb.png"):
		errors.append("[ERROR] Missing Beast Orb icon 'res://assets/ui/icons/beast_orb.png'")
	var ub_mult := PokeBallDatabase.compute_ball_multiplier("beast_orb", "nihilego", 70, 0, { "is_ultra_beast": true }, false)
	var non_ub_mult := PokeBallDatabase.compute_ball_multiplier("beast_orb", "kindlony", 10, 0, {}, false)
	checks += 1
	if absf(ub_mult - 5.0) > 0.01 or absf(non_ub_mult - 0.2) > 0.01:
		errors.append("[ERROR] Beast Orb catch multipliers wrong (UB=%.2f, non-UB=%.2f; expected 5.00/0.20)" % [ub_mult, non_ub_mult])

	# 3. Chrono-Rift 5 tiers (4 base + Corrupted Rift) & 43 Legendaries
	var tiers := ChronoRiftManager.get_rift_tiers()
	checks += 1
	if tiers.size() < 5:
		errors.append("[ERROR] chrono_rift_legendaries.json expected >= 5 tiers (including corrupted_rift), found %d" % tiers.size())
	var all_rift := ChronoRiftManager.get_all_rift_legendaries()
	checks += 1
	if all_rift.size() < 43:
		errors.append("[ERROR] chrono_rift_legendaries.json expected >= 43 Legendaries, found %d" % all_rift.size())
	for e in all_rift:
		var sp := str(e.get("species_id", ""))
		checks += 1
		if not GameState.has_species(sp):
			errors.append("[ERROR] Chrono-Rift species '%s' missing from GameState" % sp)
		var ab := str(e.get("ability_id", ""))
		checks += 1
		if not AbilityManager.has_ability_def(ab):
			errors.append("[ERROR] Chrono-Rift species '%s' invalid ability '%s'" % [sp, ab])
		for mv in (e.get("moves", []) as Array):
			checks += 1
			if not MoveDatabase.has_move(str(mv)):
				errors.append("[ERROR] Chrono-Rift species '%s' invalid move '%s'" % [sp, str(mv)])

	return checks


func _audit_postgame_side_stories(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	checks += 1
	if SideStoryManager == null:
		errors.append("[ERROR] Missing SideStoryManager autoload!")
		return checks
	var jpath := "res://data/postgame_side_stories.json"
	checks += 1
	if not FileAccess.file_exists(jpath):
		errors.append("[ERROR] Missing '%s'" % jpath)
		return checks
	for sid: String in ["fractured_sky", "echoes_of_the_accord"]:
		var def := SideStoryManager.get_story_def(sid)
		checks += 1
		if def.is_empty():
			errors.append("[ERROR] postgame_side_stories.json missing story '%s'" % sid)
			continue
		var steps_d: Dictionary = def.get("steps", {}) as Dictionary
		for st_i in range(5):
			checks += 1
			if not steps_d.has(str(st_i)):
				errors.append("[ERROR] Side story '%s' missing step '%d'" % [sid, st_i])
		var portraits: Dictionary = def.get("portraits", {}) as Dictionary
		for pk in portraits.keys():
			var pp := str(portraits[pk]).strip_edges()
			checks += 1
			if pp.is_empty() or not ResourceLoader.exists(pp):
				errors.append("[ERROR] Side story '%s' portrait '%s' missing: '%s'" % [sid, str(pk), pp])

	# Verify Fractured Sky waves & key species
	var fs := SideStoryManager.get_story_def("fractured_sky")
	var waves: Dictionary = fs.get("waves", {}) as Dictionary
	for wk: String in ["wave_1", "wave_2"]:
		var warr: Array = waves.get(wk, []) as Array
		checks += 1
		if warr.is_empty():
			errors.append("[ERROR] fractured_sky missing wave '%s'" % wk)
		for wsp in warr:
			checks += 1
			if not GameState.has_species(str(wsp)):
				errors.append("[ERROR] fractured_sky %s unknown species '%s'" % [wk, str(wsp)])
	for req_sp: String in ["nihilego", "poipole", "guzzlord", "eternatus"]:
		checks += 1
		if not GameState.has_species(req_sp):
			errors.append("[ERROR] Side stories reference unknown species '%s'" % req_sp)

	# Verify Echoes of the Accord sequential tier calibration lore (2-3 lines each)
	var ea := SideStoryManager.get_story_def("echoes_of_the_accord")
	var cals: Dictionary = ((ea.get("dialogues", {}) as Dictionary).get("tier_calibrations", {}) as Dictionary)
	for ctid: String in ["tectonic_rift", "sky_storm_rift", "sylvan_guardian_rift"]:
		checks += 1
		if not cals.has(ctid):
			errors.append("[ERROR] echoes_of_the_accord missing calibration for '%s'" % ctid)
			continue
		var clines: Array = (cals[ctid] as Dictionary).get("lines", []) as Array
		checks += 1
		if clines.size() < 2 or clines.size() > 3:
			errors.append("[ERROR] echoes_of_the_accord calibration '%s' expected 2-3 Basil lore lines, found %d" % [ctid, clines.size()])

	return checks


func _audit_ancient_paradox(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	var jpath := "res://data/ancient_paradox.json"
	checks += 1
	if not FileAccess.file_exists(jpath):
		errors.append("[ERROR] Missing '%s'" % jpath)
		return checks
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(jpath))
	if not (parsed is Dictionary):
		errors.append("[ERROR] Invalid JSON in '%s'" % jpath)
		return checks
	var arr: Array = (parsed as Dictionary).get("ancient_paradox", []) as Array
	checks += 1
	if arr.size() != 10:
		errors.append("[ERROR] ancient_paradox.json expected 10 species, found %d" % arr.size())
	for raw_p in arr:
		if not (raw_p is Dictionary):
			continue
		var p := raw_p as Dictionary
		var sp := str(p.get("species_id", "")).strip_edges().to_lower()
		checks += 1
		if not GameState.has_species(sp) or not GameState.is_ancient_paradox(sp):
			errors.append("[ERROR] Ancient Paradox species '%s' missing or unflagged" % sp)
		checks += 1
		if str(p.get("ability_id", "")) != "protosynthesis":
			errors.append("[ERROR] Ancient Paradox species '%s' ability_id must be 'protosynthesis'" % sp)
		var bs: Dictionary = p.get("base_stats", {}) as Dictionary
		for sk: String in ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
			var sv: int = int(bs.get(sk, 0))
			checks += 1
			if sv <= 0 or (sv % 2) == 0:
				errors.append("[ERROR] Ancient Paradox '%s' stat %s=%d must be odd!" % [sp, sk, sv])
		for mv in (p.get("moves", []) as Array):
			checks += 1
			if not MoveDatabase.has_move(str(mv)):
				errors.append("[ERROR] Ancient Paradox '%s' invalid move '%s'" % [sp, str(mv)])
		var spr := "res://assets/sprites/infinite_fusion/base/%s.png" % sp
		checks += 1
		if not ResourceLoader.exists(spr):
			errors.append("[ERROR] Ancient Paradox '%s' missing sprite '%s'" % [sp, spr])

	for sig_mv: String in ["hydro_steam", "burning_bulwark", "thunderclap"]:
		checks += 1
		if not MoveDatabase.has_move(sig_mv):
			errors.append("[ERROR] Missing Paradox signature move '%s'" % sig_mv)
	checks += 1
	if not AbilityManager.has_ability_def("protosynthesis"):
		errors.append("[ERROR] Missing 'protosynthesis' ability in AbilityManager")
	checks += 1
	if not RelicManager.has_relic_def("booster_energy") or not GameState.HELD_RELIC_CATALOG.has("booster_energy"):
		errors.append("[ERROR] Missing 'booster_energy' in RelicManager or HELD_RELIC_CATALOG")
	checks += 1
	if not ResourceLoader.exists("res://assets/ui/icons/booster_energy.png"):
		errors.append("[ERROR] Missing Booster Energy icon 'res://assets/ui/icons/booster_energy.png'")
	for cvfx: String in ["ultra_rift_entry", "beast_boost_surge"]:
		checks += 1
		if not MesozoicVFXManager.has_vfx_archetype(cvfx):
			errors.append("[ERROR] Missing cosmic VFX archetype '%s' in MesozoicVFXManager" % cvfx)
	checks += 1
	if not ResourceLoader.exists("res://scripts/battle/beast_boost_aura.gd"):
		errors.append("[ERROR] Missing BeastBoostAura script 'res://scripts/battle/beast_boost_aura.gd'")
	for bstat: String in ["atk", "def", "spa", "spd", "spe"]:
		checks += 1
		if not MesozoicVFXManager.BEAST_BOOST_STAT_COLORS.has(bstat):
			errors.append("[ERROR] Missing BEAST_BOOST_STAT_COLORS entry for '%s'" % bstat)

	# Kindle Museum Trophy Room Plaque Gallery & Grand Accord Pedestal checks
	for tp_res: String in [
		"res://scenes/pois/TrophyPlaqueProp.tscn",
		"res://ui/TrophyPlaqueModal.tscn",
		"res://assets/ui/icons/grand_accord_crown.png",
	]:
		checks += 1
		if not ResourceLoader.exists(tp_res):
			errors.append("[ERROR] Missing Trophy Room resource '%s'" % tp_res)
	checks += 1
	if not GameState.KEY_ITEMS_CATALOG.has("grand_accord_crown"):
		errors.append("[ERROR] Missing Key Item 'grand_accord_crown' in GameState.KEY_ITEMS_CATALOG")
	checks += 1
	if GameState.TRIPLE_BOSS_RECORD_ORDER.size() != 10:
		errors.append("[ERROR] Expected 10 entries in GameState.TRIPLE_BOSS_RECORD_ORDER, got %d" % GameState.TRIPLE_BOSS_RECORD_ORDER.size())
	checks += 1
	if GameState.format_clear_time_mmss(134.85) != "02:14.85":
		errors.append("[ERROR] GameState.format_clear_time_mmss(134.85) mismatch: '%s'" % GameState.format_clear_time_mmss(134.85))

	# 5-Region Kindle Isles Archipelago WorldMapUI & world_map_graph.json checks
	for wm_res: String in [
		"res://data/world_map_graph.json",
		"res://ui/WorldMapUI.tscn",
		"res://assets/ui/kindle_archipelago_5island_map.png",
	]:
		checks += 1
		if not ResourceLoader.exists(wm_res) and not FileAccess.file_exists(wm_res):
			errors.append("[ERROR] Missing 5-Region Archipelago resource '%s'" % wm_res)
	if OverworldManager != null:
		OverworldManager.ensure_graph_loaded()
		var regs := OverworldManager.get_archipelago_regions()
		checks += 1
		if regs.size() != 5:
			errors.append("[ERROR] Expected 5 Archipelago regions in world_map_graph.json, got %d" % regs.size())
		var all_nodes := OverworldManager.get_all_map_nodes()
		for req_n: String in [
			"basalt_haven", "basalt_haven_ferry_dock", "kindle_museum", "fuse_crucible", "proving_pit",
			"worldhearth_observatory", "obsidian_ossuary", "storm_crest_dock", "cinder_crag_dock",
			"fernhollow_cay_dock", "obsidian_reach_dock",
		]:
			checks += 1
			if OverworldManager.get_map_node(req_n).is_empty():
				errors.append("[ERROR] Missing required Archipelago map node '%s'" % req_n)
		for n_d in all_nodes:
			var spath := str(n_d.get("scene_path", ""))
			checks += 1
			if spath.is_empty() or not ResourceLoader.exists(spath):
				errors.append("[ERROR] Map node '%s' points to missing scene '%s'" % [str(n_d.get("node_id", "")), spath])
		# Verify all 10 Triple Fusion Boss Shrines are mapped & non-overlapping (>= 20px apart)
		var shrine_bosses: Dictionary = {}
		for i in range(all_nodes.size()):
			var ni: Dictionary = all_nodes[i]
			if str(ni.get("pin_category", "")) == "triple_boss_shrine":
				shrine_bosses[str(ni.get("boss_id", ""))] = true
			var pi: Vector2 = ni.get("map_pos_vec", Vector2.ZERO) as Vector2
			for j in range(i + 1, all_nodes.size()):
				var pj: Vector2 = all_nodes[j].get("map_pos_vec", Vector2.ZERO) as Vector2
				if pi.distance_to(pj) < 20.0:
					errors.append("[ERROR] Overlapping Archipelago map pins '%s' and '%s' (dist=%.1f)" % [str(ni.get("node_id", "")), str(all_nodes[j].get("node_id", "")), pi.distance_to(pj)])
		checks += 1
		if shrine_bosses.size() != 10:
			errors.append("[ERROR] Expected 10 3-Head Boss Shrine pins on Archipelago map, found %d" % shrine_bosses.size())

		# Verify every zone_id in original_legendaries.json resolves to a valid Kindle Isles map node coordinate
		var orig_path := "res://data/original_legendaries.json"
		if FileAccess.file_exists(orig_path):
			var orig_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(orig_path))
			if orig_parsed is Dictionary and (orig_parsed as Dictionary).get("legendaries") is Dictionary:
				var leg_map: Dictionary = (orig_parsed as Dictionary)["legendaries"] as Dictionary
				for leg_id in leg_map.keys():
					var leg_entry: Dictionary = leg_map[leg_id] as Dictionary
					var zid := str(leg_entry.get("zone_id", leg_entry.get("shrine_zone_id", ""))).strip_edges().to_lower()
					checks += 1
					if zid.is_empty():
						errors.append("[ERROR] original_legendaries.json['%s'] missing zone_id" % str(leg_id))
						continue
					var resolved := OverworldManager.get_map_node(zid)
					if resolved.is_empty():
						errors.append("[ERROR] original_legendaries.json['%s'] zone_id '%s' does not resolve to any map node in world_map_graph.json" % [str(leg_id), zid])
					else:
						var mp_v: Variant = resolved.get("map_pos_vec", null)
						if not (mp_v is Vector2):
							errors.append("[ERROR] original_legendaries.json['%s'] resolved node '%s' missing map_pos_vec" % [str(leg_id), str(resolved.get("node_id", ""))])

		# Verify Roaming Fulguiraptor route_1..route_11 coordinates exist in roamer_routes
		var r_graph := OverworldManager.get_roamer_route_graph()
		for r_id in GameState.ROAMING_FULGUIRAPTOR_ROUTES:
			checks += 1
			if not r_graph.has(r_id):
				errors.append("[ERROR] Roaming Fulguiraptor route '%s' missing from world_map_graph.json roamer_routes" % r_id)

	return checks


func _audit_exclusive_anomalies(errors: Array[String], _warnings: Array[String]) -> int:
	var checks: int = 0
	checks += 1
	if not FileAccess.file_exists(ExclusiveAnomaliesDB.DATA_PATH):
		errors.append("[ERROR] Missing exclusive anomalies registry: %s" % ExclusiveAnomaliesDB.DATA_PATH)
		return checks
	ExclusiveAnomaliesDB.reload()
	var ids := ExclusiveAnomaliesDB.get_all_ids()
	checks += 1
	if ids.size() < 5:
		errors.append("[ERROR] exclusive_anomalies.json expected 5 exclusive anomalies, found %d" % ids.size())
	for req_id in ["shadow_lugia", "shadow_ho_oh", "primal_dialga", "armored_mewtwo", "crystal_onix"]:
		checks += 1
		if not GameState.has_species(req_id):
			errors.append("[ERROR] Exclusive Anomaly '%s' missing from GameState" % req_id)
		var ent := ExclusiveAnomaliesDB.get_entry(req_id)
		var sig := str(ent.get("signature_move", ""))
		checks += 1
		if sig.is_empty() or not MoveDatabase.has_move(sig):
			errors.append("[ERROR] Exclusive Anomaly '%s' invalid signature move '%s'" % [req_id, sig])
	for req_rel in ["suppressor_armor", "shadow_core"]:
		checks += 1
		var de := RelicDistributionDB.get_entry(req_rel)
		if de.is_empty() or not RelicManager.has_relic_def(req_rel) or not GameState.HELD_RELIC_CATALOG.has(req_rel):
			errors.append("[ERROR] Missing Exclusive Anomaly Held Relic '%s'" % req_rel)
		elif int(de.get("price_relic_shards", 0)) != 10:
			errors.append("[ERROR] Relic '%s' expected 10 Relic Shards, got %d" % [req_rel, int(de.get("price_relic_shards", 0))])
	if ChronoRiftManager != null:
		checks += 1
		var cr_tier := ChronoRiftManager.get_rift_tier("corrupted_rift")
		if cr_tier.is_empty():
			errors.append("[ERROR] Missing 5th Chrono-Rift tier 'corrupted_rift'")
	# Verify data-driven Signature VFX Registry covers all 5 archetypes + 15 Chrono-Rift signature moves
	checks += 1
	if not FileAccess.file_exists(MesozoicVFXManager.SIGNATURE_VFX_REGISTRY_PATH):
		errors.append("[ERROR] Missing Signature VFX Registry: %s" % MesozoicVFXManager.SIGNATURE_VFX_REGISTRY_PATH)
	else:
		MesozoicVFXManager.reload_signature_registry()
		for arch_mid in MesozoicVFXManager.CHRONO_RIFT_ARCHETYPE_MOVE_IDS:
			checks += 1
			var amv := MoveDatabase.get_move(arch_mid)
			var areg := MesozoicVFXManager.get_signature_vfx_entry(arch_mid)
			if amv == null or areg.is_empty() or (not amv.vfx_id.begins_with("sig_arch_") and not amv.vfx_id.begins_with("sig_leg_")):
				errors.append("[ERROR] Chrono-Rift signature move '%s' missing archetype VFX registry entry" % arch_mid)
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
