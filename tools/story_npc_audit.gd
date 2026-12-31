#!/usr/bin/env -S godot --headless --script
extends SceneTree

## Amber Epoch — Story, NPC, Soft-Lock & Overworld Portal/Spawn Audit
## Usage:
##   godot --headless --path . --script res://tools/story_npc_audit.gd
##
## Verifies:
##  1. All JSON files parse cleanly with zero broken scene refs or placeholder text
##  2. All core NPCs (ginkgo, vex, taro, orin, talon) exist across scenes/scripts/dialogues
##  3. Zero soft-lock story flags (flags checked without any writer)
##  4. Every ZoneTransitionPortal and OverworldWarp across every `.tscn` resolves
##     `target_scene_path` to an existing `.tscn` AND a matching `Marker2D` (`target_spawn_id`)

# --- Configuration ---
const IGNORE_DIRS: Array[String] = [".godot", ".git", "addons", "_visual_check", "tools"]

const REQUIRED_CORE_NPCS: Array[String] = [
	"ginkgo",
	"vex",
	"taro",
	"orin",
	"talon"
]

const KNOWN_SYSTEM_FLAGS: Array[String] = [
	"act2_ash_squall_triggered",
	"act3_caldera_cleared",
	"has_shiny_charm"
]

const PLACEHOLDER_PATTERNS: Array[String] = [
	"TODO",
	"FIXME",
	"TBD",
	"PLACEHOLDER",
	"LOREM IPSUM",
	"INSERT_TEXT",
	"TEMP_DIALOGUE"
]

# --- Audit State ---
var _errors: Array[String] = []
var _warnings: Array[String] = []

var _flags_set: Dictionary = {}          # flag_name -> Array[String]
var _flags_checked: Dictionary = {}      # flag_name -> Array[String]
var _npc_mentions: Dictionary = {}       # npc_keyword -> int
var _story_flag_consts: Dictionary = {}  # CONST_NAME -> flag_string

var _scene_spawns: Dictionary = {}       # res://...tscn -> Dictionary(lower_spawn_id -> true)
var _portal_entries: Array[Dictionary] = []

var _re_flag_set: RegEx
var _re_flag_set_const: RegEx
var _re_flag_check: RegEx
var _re_flag_check_const: RegEx
var _re_table_flag_writer: RegEx
var _re_trial_const_writer: RegEx
var _re_scene_ref: RegEx
var _re_placeholder: RegEx
var _re_ext_res: RegEx
var _re_node_header: RegEx
var _re_script_ref: RegEx
var _re_prop_str: RegEx


func _init() -> void:
	_compile_regexes()
	_load_story_flag_constants()
	for npc in REQUIRED_CORE_NPCS:
		_npc_mentions[npc] = 0

	print("=== AMBER EPOCH: STORY, NPC & PORTAL-SPAWN AUDIT ===")

	var all_files: Array[String] = []
	_collect_files("res://", all_files)

	var json_count := 0
	var scene_count := 0
	var script_count := 0

	for path in all_files:
		var ext := path.get_extension().to_lower()
		match ext:
			"json":
				json_count += 1
				_audit_json_file(path)
			"tscn":
				scene_count += 1
				_audit_text_file(path, true)
				_index_scene_spawns_and_portals(path)
			"gd":
				script_count += 1
				_audit_text_file(path, false)

	_evaluate_cross_references()
	_evaluate_portal_spawns()
	_print_summary(json_count, scene_count, script_count)

	quit(1 if not _errors.is_empty() else 0)


func _compile_regexes() -> void:
	# A literal flag is a complete argument. A concatenated prefix is
	# neither a read nor a write of a flag with that name.
	_re_flag_set = RegEx.new()
	_re_flag_set.compile("(?:set_flag|unlock_flag|complete_flag|set_story_flag)\\s*\\(\\s*[\"']([a-zA-Z0-9_\\-]+)[\"'](?=\\s*[,\\)])")

	_re_flag_set_const = RegEx.new()
	_re_flag_set_const.compile("(?:set_flag|unlock_flag|complete_flag|set_story_flag)\\s*\\(\\s*(?:GameState\\.)?StoryFlags\\.([A-Z0-9_]+)")

	_re_flag_check = RegEx.new()
	_re_flag_check.compile("(?:has_flag|get_flag|check_flag|is_flag_set)\\s*\\(\\s*[\"']([a-zA-Z0-9_\\-]+)[\"'](?=\\s*[,\\)])")

	_re_flag_check_const = RegEx.new()
	_re_flag_check_const.compile("(?:has_flag|get_flag|check_flag|is_flag_set)\\s*\\(\\s*(?:GameState\\.)?StoryFlags\\.([A-Z0-9_]+)")

	_re_table_flag_writer = RegEx.new()
	_re_table_flag_writer.compile("(?:[\"']flag[\"']\\s*:\\s*[\"']((?:milestone_|has_)[a-zA-Z0-9_]+)[\"']|[\"'](?:flag_on_victory|flag_on_capture)[\"'](?:\\s*:\\s*|\\]\\s*=\\s*)[\"']([a-zA-Z0-9_\\-]+)[\"'])")

	_re_trial_const_writer = RegEx.new()
	_re_trial_const_writer.compile("(?:[\"'](?:trial_\\d+_[a-z0-9_]+|event_flag_to_set|secondary_event_flag)[\"']\\s*:|event_flag_to_set\\s*=)\\s*(?:GameState\\.)?StoryFlags\\.([A-Z0-9_]+)")

	_re_scene_ref = RegEx.new()
	_re_scene_ref.compile("[\"'](res://[^\"'\\s]+\\.tscn)[\"']")

	_re_placeholder = RegEx.new()
	_re_placeholder.compile("(?i)\\b(" + "|".join(PLACEHOLDER_PATTERNS) + ")\\b")

	_re_ext_res = RegEx.new()
	_re_ext_res.compile("\\[ext_resource[^\\]]*path=\"([^\"]+)\"[^\\]]*id=\"([^\"]+)\"")

	_re_node_header = RegEx.new()
	_re_node_header.compile("^\\[node\\s+name=\"([^\"]+)\"(?:\\s+type=\"([^\"]+)\")?")

	_re_script_ref = RegEx.new()
	_re_script_ref.compile("^script\\s*=\\s*ExtResource\\(\"([^\"]+)\"\\)")

	_re_prop_str = RegEx.new()
	_re_prop_str.compile("^([a-zA-Z0-9_]+)\\s*=\\s*\"([^\"]*)\"")


func _load_story_flag_constants() -> void:
	var sf_path := "res://scripts/core/story_flags.gd"
	if not FileAccess.file_exists(sf_path):
		return
	var raw := FileAccess.get_file_as_string(sf_path)
	var re_c := RegEx.new()
	re_c.compile("const\\s+([A-Z0-9_]+)\\s*(?::\\s*String)?\\s*:?=\\s*[\"']([a-zA-Z0-9_\\-]+)[\"']")
	for m in re_c.search_all(raw):
		_story_flag_consts[m.get_string(1)] = m.get_string(2)


func _collect_files(dir_path: String, out_files: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return

	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if fname.begins_with("."):
			fname = dir.get_next()
			continue
		var full_path := dir_path.path_join(fname)
		if dir.current_is_dir():
			if not (fname in IGNORE_DIRS):
				_collect_files(full_path, out_files)
		else:
			out_files.append(full_path)
		fname = dir.get_next()
	dir.list_dir_end()


# --- JSON Dialogue & Data Scanner ---
func _audit_json_file(path: String) -> void:
	var raw := FileAccess.get_file_as_string(path)
	if raw.strip_edges().is_empty():
		_warnings.append("[EMPTY JSON] %s" % path)
		return

	var parsed = JSON.parse_string(raw)
	if parsed == null:
		_errors.append("[INVALID JSON] Failed to parse %s" % path)
		return

	_scan_npc_keywords(raw)
	_walk_json_node(parsed, path, "root")


func _walk_json_node(node: Variant, path: String, key_path: String) -> void:
	if node is Dictionary:
		for k in node.keys():
			var key_str := str(k).to_lower()
			var val = node[k]

			if val is String and not val.strip_edges().is_empty():
				if key_str in ["set_flag", "sets_flag", "unlock_flag", "grant_flag"]:
					_record_flag(_flags_set, val, path)
					# RoamingLegendaryManager also consumes these to restore a roaming group.
					if key_str == "unlock_flag" and path == "res://data/roaming_legendaries.json":
						_record_flag(_flags_checked, val, path)
				elif key_str in ["required_flag", "requires_flag", "check_flag", "respawn_flag", "condition_flag"]:
					_record_flag(_flags_checked, val, path)
				elif key_str in ["target_scene", "next_scene", "scene_path"] and val.begins_with("res://"):
					if not FileAccess.file_exists(val):
						_errors.append("[BROKEN SCENE REF] %s (%s) -> missing %s" % [path, key_path, val])

			if key_str in ["lines", "dialogue", "entries"] and val is Array and val.is_empty():
				_warnings.append("[EMPTY DIALOGUE] %s (%s.%s) has 0 lines" % [path, key_path, k])

			_walk_json_node(val, path, "%s.%s" % [key_path, k])

	elif node is Array:
		for i in range(node.size()):
			_walk_json_node(node[i], path, "%s[%d]" % [key_path, i])

	elif node is String:
		var m := _re_placeholder.search(node)
		if m != null:
			_warnings.append("[PLACEHOLDER] %s (%s) contains '%s'" % [path, key_path, m.get_string()])


# --- Scene (.tscn) & Script (.gd) Scanner ---
func _audit_text_file(path: String, is_scene: bool) -> void:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return

	_scan_npc_keywords(text)
	if path == "res://scripts/quests/field_records.gd":
		# Follow the two indirect reads in the diary to the exact catalogs it
		# iterates. Other tables and unrelated flag setters still need readers.
		if text.contains("get_flag(earned[i]") and text.contains("StoryFlags.get_trial_flags()"):
			var source := FileAccess.get_file_as_string("res://scripts/core/story_flags.gd")
			var trial_flags := source.get_slice("func get_trial_flags()", 1).get_slice("])", 0)
			for key in _story_flag_consts:
				if trial_flags.contains(str(key) + ","):
					_record_flag(_flags_checked, str(_story_flag_consts[key]), path)
		if text.contains("get_flag(str(item.get(") and text.contains("in GameState.KEY_ITEMS_CATALOG:"):
			var source := FileAccess.get_file_as_string("res://scripts/core/game_state.gd")
			var items := source.get_slice("const KEY_ITEMS_CATALOG:", 1).get_slice("\n}", 0)
			for m in _re_table_flag_writer.search_all(items):
				_record_flag(_flags_checked, m.get_string(1), path)

	for m in _re_scene_ref.search_all(text):
		var ref_path := m.get_string(1)
		# A template filled by the GDScript format operator is not a literal
		# resource. Concrete scene paths are still checked below.
		if not is_scene and "%s" in ref_path and text.substr(m.get_end(), 64).strip_edges().begins_with("%"):
			continue
		if not FileAccess.file_exists(ref_path):
			_errors.append("[BROKEN TRANSITION] %s references missing scene %s" % [path, ref_path])

	# Test setup must neither invent production awards nor satisfy runtime gates.
	if not is_scene and not path.begins_with("res://tests/") and not path.begins_with("res://tools/"):
		for m in _re_flag_set.search_all(text):
			_record_flag(_flags_set, m.get_string(1), path)
		for m in _re_flag_set_const.search_all(text):
			var cname := m.get_string(1)
			if _story_flag_consts.has(cname):
				_record_flag(_flags_set, str(_story_flag_consts[cname]), path)
		for m in _re_table_flag_writer.search_all(text):
			if text.substr(m.get_end(), 32).strip_edges().begins_with("+"):
				continue
			var wflag := m.get_string(1)
			if wflag.is_empty():
				wflag = m.get_string(2)
			if not wflag.is_empty():
				_record_flag(_flags_set, wflag, path)
		for m in _re_trial_const_writer.search_all(text):
			var tcname := m.get_string(1)
			if _story_flag_consts.has(tcname):
				_record_flag(_flags_set, str(_story_flag_consts[tcname]), path)
		for m in _re_flag_check.search_all(text):
			_record_flag(_flags_checked, m.get_string(1), path)
		for m in _re_flag_check_const.search_all(text):
			var chk_c := m.get_string(1)
			if _story_flag_consts.has(chk_c):
				_record_flag(_flags_checked, str(_story_flag_consts[chk_c]), path)

	if is_scene:
		var pm := _re_placeholder.search(text)
		if pm != null:
			_warnings.append("[SCENE PLACEHOLDER] %s contains '%s'" % [path, pm.get_string()])


# --- Portal & Marker2D Spawn Indexer (.tscn) ---
func _index_scene_spawns_and_portals(scene_path: String) -> void:
	var text := FileAccess.get_file_as_string(scene_path)
	if text.is_empty():
		return

	var ext_map: Dictionary = {} # ext_id -> res_path
	for em in _re_ext_res.search_all(text):
		ext_map[em.get_string(2)] = em.get_string(1)

	var spawns: Dictionary = {}
	var lines := text.split("\n")

	var cur_node_name := ""
	var cur_node_type := ""
	var cur_script_path := ""
	var cur_target_scene := ""
	var cur_target_spawn := ""

	for raw_line in lines:
		var line := raw_line.strip_edges()
		if line.begins_with("[node "):
			_record_portal_if_applicable(scene_path, cur_node_name, cur_node_type, cur_script_path, cur_target_scene, cur_target_spawn)
			cur_node_name = ""
			cur_node_type = ""
			cur_script_path = ""
			cur_target_scene = ""
			cur_target_spawn = ""
			var nm := _re_node_header.search(line)
			if nm != null:
				cur_node_name = nm.get_string(1)
				cur_node_type = nm.get_string(2)
				if cur_node_type == "Marker2D":
					spawns[cur_node_name.to_lower()] = true
		elif line.begins_with("["):
			_record_portal_if_applicable(scene_path, cur_node_name, cur_node_type, cur_script_path, cur_target_scene, cur_target_spawn)
			cur_node_name = ""
			cur_node_type = ""
			cur_script_path = ""
			cur_target_scene = ""
			cur_target_spawn = ""
		elif not cur_node_name.is_empty():
			var sm := _re_script_ref.search(line)
			if sm != null:
				cur_script_path = str(ext_map.get(sm.get_string(1), ""))
				continue
			var pm := _re_prop_str.search(line)
			if pm != null:
				var pkey := pm.get_string(1)
				var pval := pm.get_string(2)
				if pkey == "target_scene_path":
					cur_target_scene = pval
				elif pkey == "target_spawn_id":
					cur_target_spawn = pval
				elif pkey == "metadata/spawn_id" and cur_node_type == "Marker2D":
					spawns[pval.strip_edges().to_lower()] = true
	_record_portal_if_applicable(scene_path, cur_node_name, cur_node_type, cur_script_path, cur_target_scene, cur_target_spawn)

	_scene_spawns[scene_path] = spawns


func _record_portal_if_applicable(
	scene_path: String,
	node_name: String,
	node_type: String,
	script_path: String,
	target_scene: String,
	target_spawn: String
) -> void:
	if node_name.is_empty():
		return
	var lower_script := script_path.to_lower()
	var is_portal := (
		lower_script.ends_with("zonetransitionportal.gd")
		or lower_script.ends_with("overworld_warp.gd")
		or not target_scene.is_empty()
	)
	if is_portal and (node_type == "Area2D" or lower_script.ends_with("zonetransitionportal.gd") or lower_script.ends_with("overworld_warp.gd")):
		_portal_entries.append({
			"source_scene": scene_path,
			"node_name": node_name,
			"script": script_path,
			"target_scene_path": target_scene,
			"target_spawn_id": target_spawn,
		})


func _evaluate_portal_spawns() -> void:
	for entry in _portal_entries:
		var src: String = str(entry["source_scene"])
		var nname: String = str(entry["node_name"])
		var t_scene: String = str(entry["target_scene_path"]).strip_edges()
		var t_spawn: String = str(entry["target_spawn_id"]).strip_edges()

		if t_scene.is_empty():
			_errors.append("[EMPTY PORTAL TARGET] %s:%s has empty target_scene_path" % [src, nname])
			continue
		if not FileAccess.file_exists(t_scene):
			_errors.append("[MISSING PORTAL SCENE] %s:%s -> missing %s" % [src, nname, t_scene])
			continue
		if not t_spawn.is_empty():
			var target_spawns: Dictionary = _scene_spawns.get(t_scene, {}) as Dictionary
			if not target_spawns.has(t_spawn.to_lower()):
				_errors.append(
					"[MISSING PORTAL SPAWN] %s:%s -> %s has no Marker2D named '%s'"
					% [src, nname, t_scene, t_spawn]
				)


func _scan_npc_keywords(content: String) -> void:
	var lower := content.to_lower()
	for npc in REQUIRED_CORE_NPCS:
		if lower.find(npc) != -1:
			_npc_mentions[npc] += 1


func _record_flag(bucket: Dictionary, flag_name: String, source_path: String) -> void:
	if not bucket.has(flag_name):
		bucket[flag_name] = []
	if not (source_path in bucket[flag_name]):
		bucket[flag_name].append(source_path)


func _evaluate_cross_references() -> void:
	for npc in REQUIRED_CORE_NPCS:
		if int(_npc_mentions.get(npc, 0)) == 0:
			_errors.append("[MISSING CORE NPC] No scene, script, or dialogue mentions '%s'" % npc)

	for flag_name in _flags_checked.keys():
		if not _flags_set.has(flag_name) and not (flag_name in KNOWN_SYSTEM_FLAGS):
			_errors.append(
				"[SOFT-LOCK RISK] Flag '%s' is checked in %s but never set anywhere"
				% [flag_name, ", ".join(_flags_checked[flag_name])]
			)

	for flag_name in _flags_set.keys():
		if not _flags_checked.has(flag_name):
			_warnings.append(
				"[ORPHANED FLAG] Flag '%s' is set in %s but never checked"
				% [flag_name, ", ".join(_flags_set[flag_name])]
			)


func _print_summary(json_count: int, scene_count: int, script_count: int) -> void:
	print("Scanned: %d JSONs | %d Scenes | %d Scripts | %d Portals/Warps" % [json_count, scene_count, script_count, _portal_entries.size()])
	print("Flags Tracked: %d set | %d checked" % [_flags_set.size(), _flags_checked.size()])
	print("")

	if not _warnings.is_empty():
		print("--- WARNINGS (%d) ---" % _warnings.size())
		for w in _warnings:
			print("  ", w)
		print("")

	if not _errors.is_empty():
		print("--- ERRORS (%d) ---" % _errors.size())
		for e in _errors:
			print("  ", e)
		print("")
		print("RESULT: FAILED (%d errors, %d warnings)" % [_errors.size(), _warnings.size()])
	else:
		print("RESULT: PASSED (0 errors, %d warnings)" % _warnings.size())
