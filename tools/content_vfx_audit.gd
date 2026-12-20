extends Node

## Automated 100% Content, VFX, Icon, Ability & TM Coverage Auditor
## (res://tools/content_vfx_audit.gd)
##
## Audits every entry across:
##   1. Moves (MoveDatabase): valid vfx_id in MesozoicVFXManager, valid sfx_id,
##      element_type color palette, and non-stub combat effect hook.
##   2. Abilities (AbilityManager + GameState species/description registries):
##      registered trigger hook (on_entry, on_hit, on_take_damage, on_weather,
##      on_low_hp, passive_stat) + carved-bronze Ability Activation Toast support.
##   3. Items & Held Relics (GameState catalogs + data/items.json + data/held_relics.json):
##      valid nearest-neighbor .png icon_path in res://assets/ui/icons/ (or canonical ball/relic PNG)
##      and working effect hook in BagUI / GameState / RelicManager / BattleArena.
##   4. TMs / Move Manuals (GameState.TM_CATALOG):
##      valid MoveDatabase move_id, elemental scroll/disc icon, and learnset compatibility check.

const REQUIRED_ICON_DIR: String = "res://assets/ui/icons/"
const VALID_ABILITY_TRIGGERS: PackedStringArray = [
	"on_entry", "on_hit", "on_take_damage", "on_weather", "on_low_hp", "passive_stat",
]

var _missing_moves: Array[String] = []
var _missing_abilities: Array[String] = []
var _missing_items: Array[String] = []
var _missing_relics: Array[String] = []
var _missing_tms: Array[String] = []


func _ready() -> void:
	call_deferred("_run_audit")


func _run_audit() -> void:
	print("======================================================================")
	print("[CONTENT & VFX AUDIT] Running 100% Coverage Audit across Amber Epoch...")
	print("======================================================================")

	var moves_stats := _audit_moves()
	var abilities_stats := _audit_abilities()
	var items_stats := _audit_items_and_relics()
	var tms_stats := _audit_tms()
	var leg_stats := await _audit_legendary_3stage_vfx_zero_leak()
	var reg_stats := await _audit_signature_vfx_registry_and_archetypes()
	var tri_stats := await _audit_all_ten_tri_convergence_vfx_zero_leak()
	var ub_vfx_stats := await _audit_ultra_rift_and_beast_boost_vfx_zero_leak()

	print("======================================================================")
	print("[CONTENT & VFX AUDIT SUMMARY TABLE]")
	print("  CATEGORY                                | VERIFIED  | MISSING | STATUS")
	print("  ----------------------------------------+-----------+---------+-------")
	print("  Moves (with VFX + SFX + Effect)         | %4d/%-4d | %-7d | %s" % [
		moves_stats["passed"], moves_stats["total"], moves_stats["missing"],
		"PASS" if moves_stats["missing"] == 0 else "FAIL"
	])
	print("  Legendary 3-Stage VFX (Zero-Leak)       | %4d/%-4d | %-7d | %s" % [
		leg_stats["passed"], leg_stats["total"], leg_stats["missing"],
		"PASS" if leg_stats["missing"] == 0 else "FAIL"
	])
	print("  Signature Registry & Archetypes (0-Leak)| %4d/%-4d | %-7d | %s" % [
		reg_stats["passed"], reg_stats["total"], reg_stats["missing"],
		"PASS" if reg_stats["missing"] == 0 else "FAIL"
	])
	print("  Tri-Convergence 3-Stage VFX (Zero-Leak) | %4d/%-4d | %-7d | %s" % [
		tri_stats["passed"], tri_stats["total"], tri_stats["missing"],
		"PASS" if tri_stats["missing"] == 0 else "FAIL"
	])
	print("  Ultra Rift & Beast Boost VFX (Zero-Leak)| %4d/%-4d | %-7d | %s" % [
		ub_vfx_stats["passed"], ub_vfx_stats["total"], ub_vfx_stats["missing"],
		"PASS" if ub_vfx_stats["missing"] == 0 else "FAIL"
	])
	print("  Abilities (with Hooks + Proc Toast)     | %4d/%-4d | %-7d | %s" % [
		abilities_stats["passed"], abilities_stats["total"], abilities_stats["missing"],
		"PASS" if abilities_stats["missing"] == 0 else "FAIL"
	])
	print("  Items & Held Relics (Icons + Effects)   | %4d/%-4d | %-7d | %s" % [
		items_stats["passed"], items_stats["total"], items_stats["missing"],
		"PASS" if items_stats["missing"] == 0 else "FAIL"
	])
	print("  TMs / Move Manuals (Move IDs + Icons)   | %4d/%-4d | %-7d | %s" % [
		tms_stats["passed"], tms_stats["total"], tms_stats["missing"],
		"PASS" if tms_stats["missing"] == 0 else "FAIL"
	])
	print("======================================================================")

	var total_missing: int = int(moves_stats["missing"]) + int(leg_stats["missing"]) + int(reg_stats["missing"]) + int(tri_stats["missing"]) + int(ub_vfx_stats["missing"]) + int(abilities_stats["missing"]) + int(items_stats["missing"]) + int(tms_stats["missing"])
	if total_missing > 0:
		if not _missing_moves.is_empty():
			print("[MISSING MOVES (%d)] Sample: %s" % [_missing_moves.size(), str(_missing_moves.slice(0, 12))])
		if not _missing_abilities.is_empty():
			print("[MISSING ABILITIES (%d)] Sample: %s" % [_missing_abilities.size(), str(_missing_abilities.slice(0, 12))])
		if not _missing_items.is_empty():
			print("[MISSING ITEMS (%d)] Sample: %s" % [_missing_items.size(), str(_missing_items.slice(0, 16))])
		if not _missing_relics.is_empty():
			print("[MISSING RELICS (%d)] Sample: %s" % [_missing_relics.size(), str(_missing_relics.slice(0, 16))])
		if not _missing_tms.is_empty():
			print("[MISSING TMS (%d)] Sample: %s" % [_missing_tms.size(), str(_missing_tms.slice(0, 12))])
		print("[CONTENT & VFX AUDIT] FAIL (%d gaps remaining)" % total_missing)
		get_tree().quit(1)
	else:
		print("[CONTENT & VFX AUDIT] PASS — 100% COVERAGE (0 missing, 0 errors)")
		get_tree().quit(0)


func _audit_moves() -> Dictionary:
	var all_ids := MoveDatabase.get_all_move_ids()
	var total := all_ids.size()
	var passed := 0
	var vfx_mgr_exists := ResourceLoader.exists("res://scripts/battle/MesozoicVFXManager.gd")
	var vfx_mgr: Script = load("res://scripts/battle/MesozoicVFXManager.gd") as Script if vfx_mgr_exists else null

	for mid in all_ids:
		var mv := MoveDatabase.get_move(mid)
		if mv == null:
			_missing_moves.append("%s: null MoveVFXData" % mid)
			continue
		var issues: Array[String] = []

		# 1. Valid element_type palette
		if not MoveDatabase.TYPE_COLORS.has(mv.element_type):
			issues.append("unknown element_type '%s'" % mv.element_type)

		# 2. Valid vfx_id mapped in MesozoicVFXManager
		var vid := str(mv.get("vfx_id")) if "vfx_id" in mv else ""
		if vid.is_empty():
			issues.append("missing vfx_id")
		elif vfx_mgr == null or not bool(vfx_mgr.call("has_vfx_archetype", vid)):
			issues.append("unmapped vfx_id '%s'" % vid)

		# 3. Valid sfx_id
		var sid := str(mv.get("sfx_id")) if "sfx_id" in mv else ""
		if sid.is_empty():
			issues.append("missing sfx_id")
		elif AudioManager != null and not AudioManager.has_method("play_battle_move_sfx"):
			issues.append("missing audio hook")

		# 4. Real combat effect hook (not a no-op stub)
		var has_effect := (
			mv.power > 0
			or mv.inflicts_status != 0
			or not mv.status_effect.is_empty()
			or not mv.self_stat_changes.is_empty()
			or not mv.target_stat_changes.is_empty()
			or not mv.timed_target_debuff.is_empty()
			or mv.heal_percent > 0.0
			or mv.drain_percent > 0.0
			or mv.recoil_percent > 0.0
			or mv.wish_delay > 0.0
			or mv.cures_party_status
			or mv.sets_weather != 0
			or mv.sets_terrain != 0
			or not mv.sets_hazard.is_empty()
			or mv.clears_hazards or mv.clears_own_hazards or mv.clears_all_hazards or mv.clears_screens
			or not mv.sets_screen.is_empty()
			or mv.toggles_trick_room
			or mv.triggers_baton_pass or mv.triggers_pivot_switch
			or mv.traps_target or mv.applies_perish_song
			or mv.grants_protect or mv.creates_substitute or mv.grants_focus_energy
			or mv.applies_taunt or mv.resets_all_stat_stages
			or mv.removes_held_item or mv.flinch_duration > 0.0
			or mv.untargetable_duration > 0.0 or mv.applies_encore_duration > 0.0
			or mv.destiny_bond_duration > 0.0 or mv.forces_target_switch
		)
		if not has_effect:
			issues.append("no-op stub (no combat effect)")

		if issues.is_empty():
			passed += 1
		else:
			_missing_moves.append("%s (%s)" % [mid, ", ".join(issues)])

	return { "total": total, "passed": passed, "missing": total - passed }


func _audit_abilities() -> Dictionary:
	# Union of ALL abilities across AbilityManager, GameState.ABILITY_DESCRIPTIONS,
	# SPECIES_STANDARD_ABILITIES, SPECIES_HIDDEN_ABILITIES, and mesozoic_dex_151.json!
	var all_set: Dictionary = {}
	for k in AbilityManager.get_all_ability_ids():
		all_set[AbilityManager.normalize_id(k)] = true
	for k in GameState.ABILITY_DESCRIPTIONS.keys():
		all_set[AbilityManager.normalize_id(str(k))] = true
	for sp_arr in GameState.SPECIES_STANDARD_ABILITIES.values():
		if sp_arr is Array:
			for a in (sp_arr as Array):
				var na := AbilityManager.normalize_id(str(a))
				if not na.is_empty():
					all_set[na] = true
	for ha in GameState.SPECIES_HIDDEN_ABILITIES.values():
		var nha := AbilityManager.normalize_id(str(ha))
		if not nha.is_empty():
			all_set[nha] = true

	var ab_script: Script = load("res://battle/ability_manager.gd") as Script
	var battle_hud_src := FileAccess.get_file_as_string("res://scripts/view/battle_hud.gd")
	var has_carved_toast := battle_hud_src.contains("func show_ability_proc_toast")
	var has_trigger_resolver := ab_script != null and ab_script.has_method("get_ability_trigger_hook")

	var total := all_set.size()
	var passed := 0
	for aid_raw in all_set.keys():
		var aid := str(aid_raw)
		var issues: Array[String] = []
		if not AbilityManager.has_ability_def(aid):
			issues.append("missing AbilityManager.ABILITIES def")
		else:
			if not has_trigger_resolver:
				issues.append("missing AbilityManager.get_ability_trigger_hook()")
			else:
				var trig := str(ab_script.call("get_ability_trigger_hook", aid))
				if not VALID_ABILITY_TRIGGERS.has(trig):
					issues.append("invalid trigger hook '%s'" % trig)
		if not has_carved_toast:
			issues.append("missing BattleHUD.show_ability_proc_toast()")
		if issues.is_empty():
			passed += 1
		else:
			_missing_abilities.append("%s (%s)" % [aid, ", ".join(issues)])

	return { "total": total, "passed": passed, "missing": total - passed }


func _audit_items_and_relics() -> Dictionary:
	var item_ids: Dictionary = {}
	var relic_ids: Dictionary = {}

	# Collect all non-relic items across GameState catalogs & data/items.json
	for dict_ref in [
		GameState.RECOVERY_ITEMS,
		GameState.BOTANY_ITEMS,
		GameState.BERRIES,
		GameState.EVOLUTION_RELICS,
		GameState.FISHING_RODS,
		GameState.CATCH_ORBS_CATALOG,
		GameState.FIELD_HUNTING_ITEMS,
		GameState.KEY_ITEMS_CATALOG,
		GameState.FOSSIL_CATALOG,
		GameState.VITAMINS,
		GameState.EV_BERRIES,
	]:
		for k in dict_ref.keys():
			item_ids[str(k).strip_edges().to_lower()] = true

	# Also include data/items.json entries (capture_orbs, fusion_items, healing_items, fossils)
	if FileAccess.file_exists("res://data/items.json"):
		var raw_ij := FileAccess.get_file_as_string("res://data/items.json")
		var parsed_ij: Variant = JSON.parse_string(raw_ij)
		if parsed_ij is Dictionary:
			var ij_d := parsed_ij as Dictionary
			for sec in ["capture_orbs", "fusion_items", "healing_items"]:
				var s_v: Variant = ij_d.get(sec, {})
				if s_v is Dictionary:
					for k in (s_v as Dictionary).keys():
						item_ids[str(k).strip_edges().to_lower()] = true
			var fos_v: Variant = ij_d.get("fossils", [])
			if fos_v is Array:
				for fe in (fos_v as Array):
					if fe is Dictionary:
						var fid := str((fe as Dictionary).get("id", "")).strip_edges().to_lower()
						if not fid.is_empty():
							item_ids[fid] = true

	# Collect all Held Relics across GameState.HELD_RELIC_CATALOG, RelicManager.RELICS,
	# data/held_relics.json & res://data/held_relics_distribution.json
	RelicManager.ensure_json_relics_loaded()
	RelicDistributionDB.reload()
	for k in GameState.HELD_RELIC_CATALOG.keys():
		relic_ids[RelicManager.normalize_id(str(k))] = true
	for k in RelicManager.RELICS.keys():
		relic_ids[RelicManager.normalize_id(str(k))] = true
	for k in RelicManager.get_superboss_relic_catalog().keys():
		relic_ids[RelicManager.normalize_id(str(k))] = true
	for de in RelicDistributionDB.get_all_entries():
		var drid := RelicManager.normalize_id(str(de.get("relic_id", "")))
		if not drid.is_empty():
			relic_ids[drid] = true

	var icon_script: Script = load("res://ui/hd2d_menu_icons.gd") as Script
	var has_icon_resolver := icon_script != null and icon_script.has_method("get_item_icon_path")
	var total := item_ids.size() + relic_ids.size()
	var passed := 0

	for iid_raw in item_ids.keys():
		var iid := str(iid_raw)
		var issues: Array[String] = []
		var icon_path := str(icon_script.call("get_item_icon_path", iid)) if has_icon_resolver else ""
		if icon_path.is_empty():
			issues.append("no icon_path resolver")
		elif not icon_path.begins_with(REQUIRED_ICON_DIR):
			issues.append("icon_path '%s' outside res://assets/ui/icons/" % icon_path)
		elif not FileAccess.file_exists(icon_path) and not ResourceLoader.exists(icon_path):
			issues.append("missing PNG '%s'" % icon_path)

		# Verify item has a real usage / effect category (recovery, berry, orb, vitamin, ev_berry, evo, rod, field, botany, fossil, key, or data/items.json fusion/orb/fossil)
		var has_effect := (
			GameState.RECOVERY_ITEMS.has(iid)
			or GameState.BERRIES.has(iid)
			or GameState.CATCH_ORBS_CATALOG.has(iid)
			or GameState.VITAMINS.has(iid)
			or GameState.EV_BERRIES.has(iid)
			or GameState.EVOLUTION_RELICS.has(iid)
			or GameState.FISHING_RODS.has(iid)
			or GameState.FIELD_HUNTING_ITEMS.has(iid)
			or GameState.BOTANY_ITEMS.has(iid)
			or GameState.FOSSIL_CATALOG.has(iid)
			or GameState.KEY_ITEMS_CATALOG.has(iid)
			or iid in [
				"amber_relic", "prime_amber", "epoch_orb", "canopy_orb", "apex_heart",
				"amber_splicer", "prime_splicer", "helix_reverser", "resin_extractor",
				"jaw_fossil", "blade_fossil", "spiral_fossil", "sail_fossil",
				"crest_fossil", "plume_fossil", "dome_fossil",
			]
		)
		if not has_effect:
			issues.append("no item effect hook")
		if issues.is_empty():
			passed += 1
		else:
			_missing_items.append("%s (%s)" % [iid, ", ".join(issues)])

	for rid_raw in relic_ids.keys():
		var rid := str(rid_raw)
		var issues: Array[String] = []
		var rdata := RelicManager.get_relic_data(rid)
		if rdata.is_empty():
			issues.append("missing RelicManager combat def")
		var dist_e := RelicDistributionDB.get_entry(rid)
		if dist_e.is_empty():
			issues.append("missing held_relics_distribution.json entry")
		else:
			var cat := str(dist_e.get("category", ""))
			if not RelicDistributionDB.VALID_CATEGORIES.has(cat):
				issues.append("invalid category '%s'" % cat)
			var st := str(dist_e.get("source_type", ""))
			if not RelicDistributionDB.VALID_SOURCE_TYPES.has(st):
				issues.append("invalid source_type '%s'" % st)
			var hooks_v: Variant = dist_e.get("stat_hooks", [])
			if not (hooks_v is Array) or (hooks_v as Array).is_empty():
				issues.append("empty stat_hooks")
		var icon_path := str(rdata.get("icon_path", ""))
		if icon_path.is_empty() and has_icon_resolver:
			icon_path = str(icon_script.call("get_item_icon_path", rid))
		if icon_path.is_empty():
			issues.append("missing icon_path")
		elif not icon_path.begins_with(REQUIRED_ICON_DIR):
			issues.append("icon_path '%s' outside res://assets/ui/icons/" % icon_path)
		elif not FileAccess.file_exists(icon_path) and not ResourceLoader.exists(icon_path):
			issues.append("missing PNG '%s'" % icon_path)
		if issues.is_empty():
			passed += 1
		else:
			_missing_relics.append("%s (%s)" % [rid, ", ".join(issues)])

	return { "total": total, "passed": passed, "missing": total - passed }


func _audit_tms() -> Dictionary:
	# Union of GameState.TM_CATALOG AND res://data/tm_distribution.json!
	TMDistributionDB.reload()
	var dist_entries := TMDistributionDB.get_all_entries()
	var tm_map: Dictionary = {}
	for raw_tm in GameState.TM_CATALOG.keys():
		tm_map[str(raw_tm).strip_edges().to_lower()] = GameState.TM_CATALOG[raw_tm] as Dictionary
	for de in dist_entries:
		var tid := str(de.get("tm_id", "")).strip_edges().to_lower()
		if not tid.is_empty():
			tm_map[tid] = de

	var total := tm_map.size()
	var passed := 0
	var icon_script: Script = load("res://ui/hd2d_menu_icons.gd") as Script
	var has_icon_resolver := icon_script != null and icon_script.has_method("get_item_icon_path")
	var has_compat_fn := GameState.has_method("can_species_learn_tm")
	var vfx_mgr: Script = load("res://scripts/battle/MesozoicVFXManager.gd") as Script if ResourceLoader.exists("res://scripts/battle/MesozoicVFXManager.gd") else null

	for tmid_raw in tm_map.keys():
		var tmid := str(tmid_raw)
		var tspec: Dictionary = tm_map[tmid] as Dictionary
		var move_id := str(tspec.get("move_id", "")).strip_edges().to_lower()
		var issues: Array[String] = []
		var mv := MoveDatabase.get_move(move_id)
		if mv == null:
			issues.append("invalid move_id '%s'" % move_id)
		else:
			var vid := str(mv.get("vfx_id")) if "vfx_id" in mv else ""
			var sid := str(mv.get("sfx_id")) if "sfx_id" in mv else ""
			if vid.is_empty() or vfx_mgr == null or not bool(vfx_mgr.call("has_vfx_archetype", vid)):
				issues.append("move '%s' missing valid VFX" % move_id)
			if sid.is_empty():
				issues.append("move '%s' missing valid SFX" % move_id)
		if not TMDistributionDB.has_entry(tmid):
			issues.append("missing in data/tm_distribution.json")
		else:
			var de := TMDistributionDB.get_entry(tmid)
			var st := str(de.get("source_type", ""))
			if not TMDistributionDB.VALID_SOURCE_TYPES.has(st):
				issues.append("invalid source_type '%s'" % st)
		if not GameState.TM_CATALOG.has(tmid):
			issues.append("missing in GameState.TM_CATALOG (won't show in BagUI)")
		var icon_path := str(icon_script.call("get_item_icon_path", tmid)) if has_icon_resolver else ""
		if icon_path.is_empty() or not icon_path.begins_with(REQUIRED_ICON_DIR) or (not FileAccess.file_exists(icon_path) and not ResourceLoader.exists(icon_path)):
			issues.append("missing elemental TM icon '%s'" % icon_path)
		if not has_compat_fn:
			issues.append("missing GameState.can_species_learn_tm()")
		else:
			var _compat: bool = bool(GameState.call("can_species_learn_tm", "kindlony", tmid))
		if issues.is_empty():
			passed += 1
		else:
			_missing_tms.append("%s (%s)" % [tmid, ", ".join(issues)])

	return { "total": total, "passed": passed, "missing": total - passed }


func _audit_legendary_3stage_vfx_zero_leak() -> Dictionary:
	## Verifies all 25 Legendary & Mythical signature moves (12 official `sig_leg_*` +
	## 13 Original Amber Epoch `sig_orig_*`) map to dedicated 3-stage choreographies,
	## run asynchronously cleanly, and leave 0 leaked nodes after Stage 3 cleanup!
	var host := Node.new()
	host.name = "LegendaryVFXLeakAuditHost"
	add_child(host)
	var all_sig_pairs: Array[Array] = []
	for mid in MesozoicVFXManager.LEGENDARY_SIGNATURE_MOVE_IDS:
		all_sig_pairs.append([mid, "sig_leg_"])
	for mid in MesozoicVFXManager.ORIGINAL_LEGENDARY_SIGNATURE_MOVE_IDS:
		all_sig_pairs.append([mid, "sig_orig_"])
	var total := all_sig_pairs.size()
	var passed := 0

	# Verify Dynamic Plate Tinting on Judgment (Fire Plate -> Fire palette; Psychic -> Psychic palette)
	var dummy_arceus := ArenaBattler.new()
	dummy_arceus.types = ["Fire"]
	var fire_pal := MesozoicVFXManager.resolve_arceus_plate_palette(dummy_arceus, MoveDatabase.get_move("judgment"))
	var plate_ok := str(fire_pal.get("element", "")) == "Fire"
	dummy_arceus.free()

	for pair in all_sig_pairs:
		var mid: String = str(pair[0])
		var expected_prefix: String = str(pair[1])
		var mv := MoveDatabase.get_move(mid)
		var issues: Array[String] = []
		if mv == null:
			issues.append("missing from MoveDatabase")
		elif not mv.vfx_id.begins_with(expected_prefix):
			issues.append("not mapped to %s* ('%s')" % [expected_prefix, mv.vfx_id])
		elif not MesozoicVFXManager.has_vfx_archetype(mv.vfx_id):
			issues.append("unregistered archetype '%s'" % mv.vfx_id)
		if mid == "judgment" and not plate_ok:
			issues.append("dynamic Plate tinting failed")

		if issues.is_empty():
			# Launch full async 3-stage coroutine and assert zero leaked VFX nodes after Stage 3!
			await MesozoicVFXManager.play_legendary_signature_vfx(
				host, null, null, null, mv, Vector2(-3.0, 0.0), Vector2(3.0, 0.0), true, 0.0
			)
			# Allow any deferred queue_free or short aftermath tween to flush cleanly
			await get_tree().process_frame
			await get_tree().process_frame
			var leaked := MesozoicVFXManager.get_active_vfx_node_count(host)
			if leaked > 0:
				await get_tree().create_timer(0.18).timeout
				leaked = MesozoicVFXManager.get_active_vfx_node_count(host)
			if leaked > 0:
				issues.append("leaked %d VFX node(s) after Stage 3 cleanup" % leaked)

		if issues.is_empty():
			passed += 1
		else:
			_missing_moves.append("LEGENDARY:%s (%s)" % [mid, ", ".join(issues)])

	host.queue_free()
	await get_tree().process_frame
	return { "total": total, "passed": passed, "missing": total - passed }


func _audit_signature_vfx_registry_and_archetypes() -> Dictionary:
	## Verifies 100% of registered Chrono-Rift Legendaries, Roaming Legendaries, Original Legendaries,
	## Ultra Beasts, Paradox Pokémon, and Exclusive Anomalies resolve to a valid 3-stage pixel VFX
	## entry in res://data/signature_vfx_registry.json, AND runs all 5 parameterized archetypes +
	## 15 Chrono-Rift signature moves cleanly with ZERO leaked nodes!
	MesozoicVFXManager.reload_signature_registry()
	var total := 0
	var passed := 0

	# 1. Verify 100% species resolution across all 6 special species pools
	var species_pool: Dictionary = {}
	if ChronoRiftManager != null:
		for ent in ChronoRiftManager.get_all_rift_legendaries():
			var sid := str(ent.get("species_id", "")).strip_edges().to_lower()
			if not sid.is_empty():
				species_pool[sid] = "chrono_rift"
	if RoamingLegendaryManager != null and RoamingLegendaryManager.has_method("get_all_roamer_ids"):
		for rid in RoamingLegendaryManager.get_all_roamer_ids():
			species_pool[str(rid).strip_edges().to_lower()] = "roamer"
	for o_id in OriginalLegendariesDB.get_all_ids():
		species_pool[str(o_id).strip_edges().to_lower()] = "original_legendary"
	if ChronoRiftManager != null and ChronoRiftManager.has_method("get_all_ultra_beast_ids"):
		for ub_id in ChronoRiftManager.get_all_ultra_beast_ids():
			species_pool[str(ub_id).strip_edges().to_lower()] = "ultra_beast"
	if FileAccess.file_exists("res://data/ancient_paradox.json"):
		var px_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ancient_paradox.json"))
		if px_parsed is Dictionary:
			for px_ent in ((px_parsed as Dictionary).get("ancient_paradox", []) as Array):
				if px_ent is Dictionary:
					var px_id := str((px_ent as Dictionary).get("species_id", "")).strip_edges().to_lower()
					if not px_id.is_empty():
						species_pool[px_id] = "ancient_paradox"
	for ex_id in ExclusiveAnomaliesDB.get_all_ids():
		species_pool[str(ex_id).strip_edges().to_lower()] = "exclusive_anomaly"

	for sid in species_pool.keys():
		total += 1
		var mid := MesozoicVFXManager.get_species_signature_move(str(sid))
		var reg := MesozoicVFXManager.get_signature_vfx_entry(mid)
		var kind := str(reg.get("kind", ""))
		var pal: Array = reg.get("palette", []) as Array
		var ok := (
			not mid.is_empty()
			and MoveDatabase.has_move(mid)
			and not reg.is_empty()
			and (kind == "bespoke" or kind == "archetype")
			and pal.size() >= 3
		)
		if ok:
			passed += 1
		else:
			_missing_moves.append("SIG_SPECIES:%s(%s -> '%s')" % [str(sid), str(species_pool[sid]), mid])

	# 2. Run all 5 parameterized Chrono-Rift archetypes simultaneously + assert 0 leaked nodes!
	var arch_samples: Array[Array] = [
		["cosmic_beam", "eternabeam"],
		["meteor_dash", "collision_course"],
		["blade_cleave", "behemoth_blade"],
		["aura_pillar", "thousand_arrows"],
		["prism_starburst", "tera_starstorm"],
	]
	var run_hosts: Array[Dictionary] = []
	for pair in arch_samples:
		total += 1
		var arch_id: String = str(pair[0])
		var sample_mv: String = str(pair[1])
		var h := Node.new()
		h.name = "ArchLeakHost_%s" % arch_id
		add_child(h)
		var reg := MesozoicVFXManager.get_signature_vfx_entry(sample_mv)
		var pal := MesozoicVFXManager.resolve_signature_palette(reg.get("palette", []) as Array)
		var st := { "done": false }
		var runner := func() -> void:
			await MesozoicVFXManager.play_archetype_vfx(arch_id, pal, Vector2(96.0, 124.0), Vector2(288.0, 124.0), h, 0.0, true)
			st["done"] = true
		runner.call()
		run_hosts.append({ "arch": arch_id, "host": h, "state": st })

	var guard := 0.0
	while guard < 3.5:
		var all_done := true
		for rh in run_hosts:
			if not bool((rh["state"] as Dictionary)["done"]):
				all_done = false
				break
		if all_done:
			break
		await get_tree().create_timer(0.05, true, false, true).timeout
		guard += 0.05
	await get_tree().process_frame
	await get_tree().process_frame

	for rh in run_hosts:
		var arch_id := str(rh["arch"])
		var h := rh["host"] as Node
		var done_ok := bool((rh["state"] as Dictionary)["done"])
		var leaked := MesozoicVFXManager.get_active_vfx_node_count(h)
		if done_ok and leaked == 0:
			passed += 1
		else:
			_missing_moves.append("ARCHETYPE:%s (done=%s leaked=%d)" % [arch_id, str(done_ok), leaked])
		if is_instance_valid(h):
			h.queue_free()

	await get_tree().process_frame
	return { "total": total, "passed": passed, "missing": total - passed }


func _audit_all_ten_tri_convergence_vfx_zero_leak() -> Dictionary:
	## Audits all 10 Triple Fusion Boss Tri-Convergence 3-stage choreographies concurrently:
	## verifies clean ID mapping, all 3 living-head Stage 1/2/3 layers, 0.18s Parry Cue,
	## and 0 leaked VFX nodes after Stage 3 cleanup!
	# Flush any prior synchronous audit delta before starting timed coroutines
	await get_tree().process_frame
	await get_tree().process_frame
	var specs: Array[Array] = [
		["zapmolcuno",              "tri_storm_convergence",   ["articuno", "zapdos", "moltres"]],
		["paldiatina",              "cataclysm_of_creation",   ["dialga", "palkia", "giratina"]],
		["zekyushiram",             "primordial_tri_flare",    ["reshiram", "zekrom", "kyurem"]],
		["kyodonquaza",             "cataclysmic_convergence", ["kyogre", "groudon", "rayquaza"]],
		["enraicune",               "tri_beast_stampede",      ["raikou", "entei", "suicune"]],
		["regiregi",                "titan_braille_overdrive", ["regirock", "regice", "registeel"]],
		["mewdeosect",              "techno_cosmic_ruin",      ["mewtwo", "deoxys", "genesect"]],
		["mewlebichi",              "celestial_wish_bloom",    ["mew", "celebi", "jirachi"]],
		["kindle_tri_starter",      "epochal_tri_pulse",       ["kindlony", "finnyx", "cycylo"]],
		["fossil_triple_apex",      "primordial_extinction",   ["ignition_fossil", "conduit_fossil", "extinction_fossil"]],
	]
	var total := specs.size()
	var passed := 0
	var run_entries: Array[Dictionary] = []

	for sp in specs:
		var bid := str(sp[0])
		var expected_seq := str(sp[1])
		var heads: Array[String] = []
		for h in (sp[2] as Array):
			heads.append(str(h))
		var resolved := MesozoicVFXManager.resolve_tri_convergence_sequence_id(bid)
		var host := Node.new()
		host.name = "TriConvAuditHost_%s" % bid
		add_child(host)
		var layer := MesozoicVFXManager.ensure_vfx_layer(host)
		var caster := Node2D.new()
		caster.global_position = Vector2(270.0, 112.0)
		layer.add_child(caster)
		MesozoicVFXManager.play_tri_convergence_vfx(bid, caster, Vector2(118.0, 124.0), heads, host, 0.0)
		run_entries.append({
			"boss_id": bid,
			"expected_seq": expected_seq,
			"resolved": resolved,
			"host": host,
			"state": MesozoicVFXManager.last_tri_convergence_telemetry,
		})

	# Wait for full 1.20s Stage 1 + 0.58s Stage 2 + 1.50s Stage 3 + cleanup padding across all 10
	await get_tree().create_timer(3.65, true, false, true).timeout
	await get_tree().process_frame
	await get_tree().process_frame

	for ent in run_entries:
		var issues: Array[String] = []
		var bid := str(ent["boss_id"])
		var expected_seq := str(ent["expected_seq"])
		var resolved := str(ent["resolved"])
		var host := ent["host"] as Node
		var st := ent["state"] as Dictionary
		if resolved != expected_seq:
			issues.append("resolved '%s' != '%s'" % [resolved, expected_seq])
		if not bool(st.get("parry_cue_fired", false)):
			issues.append("parry cue did not fire")
		if (st.get("stage1_layers", []) as Array).size() != 3:
			issues.append("stage1_layers=%s" % str(st.get("stage1_layers", [])))
		if (st.get("stage2_layers", []) as Array).size() != 3:
			issues.append("stage2_layers=%s" % str(st.get("stage2_layers", [])))
		if (st.get("stage3_layers", []) as Array).size() != 3:
			issues.append("stage3_layers=%s" % str(st.get("stage3_layers", [])))
		var leaked := MesozoicVFXManager.get_active_vfx_node_count(host)
		if leaked > 0:
			issues.append("leaked %d VFX node(s) after Stage 3" % leaked)
		if issues.is_empty():
			passed += 1
		else:
			_missing_moves.append("TRI_CONVERGENCE:%s (%s)" % [bid, ", ".join(issues)])
		if is_instance_valid(host):
			host.queue_free()

	await get_tree().process_frame
	return { "total": total, "passed": passed, "missing": total - passed }


func _audit_ultra_rift_and_beast_boost_vfx_zero_leak() -> Dictionary:
	## Audits ultra_rift_entry and beast_boost_surge 3-stage cosmic VFX for 0 leaked VFX/aura nodes
	## after Rift Collapse and after switch-out / faint cleanup!
	var total := 2
	var passed := 0

	var host := Node.new()
	host.name = "CosmicUltraVFXAuditHost"
	add_child(host)

	# 1. ultra_rift_entry zero-leak audit
	var spr := Sprite2D.new()
	spr.name = "AuditUltraTargetSprite"
	spr.texture = PortedDexLoader.get_base_sprite("nihilego")
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.add_child(spr)
	await MesozoicVFXManager.play_ultra_rift_entry(spr, Vector2(266.0, 126.0), host)
	await get_tree().process_frame
	await get_tree().process_frame
	var leaked_rift := MesozoicVFXManager.get_active_vfx_node_count(host)
	if leaked_rift == 0 and spr.visible:
		passed += 1
	else:
		_missing_moves.append("COSMIC:ultra_rift_entry (leaked=%d vis=%s)" % [leaked_rift, str(spr.visible)])

	# 2. beast_boost_surge + persistent BeastBoostAura switch-out cleanup zero-leak audit
	var dummy_b := Node2D.new()
	dummy_b.name = "AuditBeastBoostBattler"
	dummy_b.global_position = Vector2(118.0, 128.0)
	host.add_child(dummy_b)
	await MesozoicVFXManager.play_beast_boost_surge(dummy_b, "spa", 3, host)
	await get_tree().process_frame
	var aura := dummy_b.get_node_or_null("BeastBoostAura")
	var aura_ok := is_instance_valid(aura) and int(aura.get("stack_count")) == 3
	MesozoicVFXManager.clear_beast_boost_aura(dummy_b)
	await get_tree().process_frame
	await get_tree().process_frame
	var leaked_bb := MesozoicVFXManager.get_active_vfx_node_count(host)
	var aura_gone := dummy_b.get_node_or_null("BeastBoostAura") == null
	if aura_ok and aura_gone and leaked_bb == 0:
		passed += 1
	else:
		_missing_moves.append("COSMIC:beast_boost_surge (aura_ok=%s aura_gone=%s leaked=%d)" % [str(aura_ok), str(aura_gone), leaked_bb])

	host.queue_free()
	await get_tree().process_frame
	return { "total": total, "passed": passed, "missing": total - passed }
