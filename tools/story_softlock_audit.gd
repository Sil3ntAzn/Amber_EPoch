#!/usr/bin/env -S godot --headless --script
extends SceneTree

# --- Configuration ---
const IGNORE_DIRS: Array[String] = [".godot", ".git", "addons", "_visual_check", "tools"]

# Core cast & faction keywords that must appear in at least one scene or dialogue file
const REQUIRED_CORE_NPCS: Array[String] = [
	"ginkgo",
	"vex",
	"taro",
	"orin",
	"talon"
]

# Built-in or engine-managed flags that are valid even if not set in dialogue JSONs
const KNOWN_SYSTEM_FLAGS: Array[String] = [
	"act2_ash_squall_triggered",
	"act3_caldera_cleared",
	"has_shiny_charm",
	"defeated_prehistoric_joey",
	"defeated_suspicious_rock",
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

var _flags_set: Dictionary = {}       # flag_name -> Array[String] (file paths)
var _flags_checked: Dictionary = {}   # flag_name -> Array[String] (file paths)
var _npc_mentions: Dictionary = {}    # npc_keyword -> int
var _story_flag_consts: Dictionary = {} # CONST_NAME -> flag_string (from story_flags.gd)

var _re_flag_set: RegEx
var _re_flag_set_const: RegEx
var _re_flag_check: RegEx
var _re_flag_check_const: RegEx
var _re_table_flag_writer: RegEx
var _re_trial_const_writer: RegEx
var _re_scene_ref: RegEx
var _re_placeholder: RegEx


func _init() -> void:
	_compile_regexes()
	_load_story_flag_constants()
	for npc in REQUIRED_CORE_NPCS:
		_npc_mentions[npc] = 0

	print("=== AMBER EPOCH: STORY, NPC & SOFT-LOCK AUDIT ===")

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
			"gd":
				script_count += 1
				_audit_text_file(path, false)

	_evaluate_cross_references()
	_print_summary(json_count, scene_count, script_count)

	quit(1 if not _errors.is_empty() else 0)


func _compile_regexes() -> void:
	_re_flag_set = RegEx.new()
	_re_flag_set.compile("(?:set_flag|unlock_flag|complete_flag|set_story_flag)\\s*\\(\\s*[\"']([a-zA-Z0-9_\\-]+)[\"']")

	_re_flag_set_const = RegEx.new()
	_re_flag_set_const.compile("(?:set_flag|unlock_flag|complete_flag|set_story_flag)\\s*\\(\\s*(?:GameState\\.)?StoryFlags\\.([A-Z0-9_]+)")

	_re_flag_check = RegEx.new()
	_re_flag_check.compile("(?:has_flag|get_flag|check_flag|is_flag_set)\\s*\\(\\s*[\"']([a-zA-Z0-9_\\-]+)[\"']")

	_re_flag_check_const = RegEx.new()
	_re_flag_check_const.compile("(?:has_flag|get_flag|check_flag|is_flag_set)\\s*\\(\\s*(?:GameState\\.)?StoryFlags\\.([A-Z0-9_]+)")

	_re_table_flag_writer = RegEx.new()
	_re_table_flag_writer.compile("[\"'](?:flag|flag_on_victory|flag_on_capture)[\"'](?:\\s*:\\s*|\\s*\\]\\s*=\\s*)[\"']([a-zA-Z0-9_]+)[\"']")

	_re_trial_const_writer = RegEx.new()
	_re_trial_const_writer.compile("(?:[\"'](?:trial_\\d+_[a-z0-9_]+|event_flag_to_set|secondary_event_flag)[\"']\\s*:|event_flag_to_set\\s*=)\\s*(?:GameState\\.)?StoryFlags\\.([A-Z0-9_]+)")

	_re_scene_ref = RegEx.new()
	_re_scene_ref.compile("[\"'](res://[^\"'\\s]+\\.tscn)[\"']")

	_re_placeholder = RegEx.new()
	_re_placeholder.compile("(?i)\\b(" + "|".join(PLACEHOLDER_PATTERNS) + ")\\b")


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
	var name := dir.get_next()
	while not name.is_empty():
		if name.begins_with("."):
			name = dir.get_next()
			continue

		var full_path := dir_path.path_join(name)
		if dir.current_is_dir():
			if not (name in IGNORE_DIRS):
				_collect_files(full_path, out_files)
		else:
			out_files.append(full_path)
		name = dir.get_next()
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

			# Track story flag keys in dialogue/quest JSONs
			if val is String and not val.strip_edges().is_empty():
				if key_str in ["set_flag", "sets_flag", "unlock_flag", "grant_flag"]:
					_record_flag(_flags_set, val, path)
				elif key_str in ["required_flag", "requires_flag", "check_flag", "respawn_flag", "condition_flag"]:
					_record_flag(_flags_checked, val, path)
				elif key_str in ["target_scene", "next_scene", "scene_path"] and val.begins_with("res://"):
					if not FileAccess.file_exists(val):
						_errors.append("[BROKEN SCENE REF] %s (%s) -> missing %s" % [path, key_path, val])

			# Flag empty dialogue arrays that could soft-lock cutscenes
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

	# 1. Check for broken .tscn references (door transitions, warp targets, etc.)
	for m in _re_scene_ref.search_all(text):
		var ref_path := m.get_string(1)
		if not FileAccess.file_exists(ref_path):
			_errors.append("[BROKEN TRANSITION] %s references missing scene %s" % [path, ref_path])

	# 2. Extract flag writes & reads from GDScript (both literal strings and StoryFlags constants)
	if not is_scene:
		for m in _re_flag_set.search_all(text):
			_record_flag(_flags_set, m.get_string(1), path)
		for m in _re_flag_set_const.search_all(text):
			var cname := m.get_string(1)
			if _story_flag_consts.has(cname):
				_record_flag(_flags_set, str(_story_flag_consts[cname]), path)
		for m in _re_table_flag_writer.search_all(text):
			_record_flag(_flags_set, m.get_string(1), path)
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

	# 3. Check placeholder text inside scene labels/exported dialogue
	if is_scene:
		var pm := _re_placeholder.search(text)
		if pm != null:
			_warnings.append("[SCENE PLACEHOLDER] %s contains '%s'" % [path, pm.get_string()])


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


# --- Cross-Reference Checks ---
func _evaluate_cross_references() -> void:
	# 1. Missing core NPCs
	for npc in REQUIRED_CORE_NPCS:
		if int(_npc_mentions.get(npc, 0)) == 0:
			_errors.append("[MISSING CORE NPC] No scene, script, or dialogue mentions '%s'" % npc)

	# 2. Soft-lock risk: flags checked as requirements but never set anywhere
	for flag_name in _flags_checked.keys():
		if not _flags_set.has(flag_name) and not (flag_name in KNOWN_SYSTEM_FLAGS):
			_errors.append(
				"[SOFT-LOCK RISK] Flag '%s' is checked in %s but never set anywhere"
				% [flag_name, ", ".join(_flags_checked[flag_name])]
			)

	# 3. Orphaned flags: set somewhere but never read
	for flag_name in _flags_set.keys():
		if not _flags_checked.has(flag_name):
			_warnings.append(
				"[ORPHANED FLAG] Flag '%s' is set in %s but never checked"
				% [flag_name, ", ".join(_flags_set[flag_name])]
			)


func _print_summary(json_count: int, scene_count: int, script_count: int) -> void:
	print("Scanned: %d JSONs | %d Scenes | %d Scripts" % [json_count, scene_count, script_count])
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
