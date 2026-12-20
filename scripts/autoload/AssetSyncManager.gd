extends Node
## Runtime External Asset & Data Sync Autoload (res://scripts/autoload/AssetSyncManager.gd)
##
## Works both in the Godot Editor and in exported standalone builds (AmberEpoch.exe):
##   1. `ensure_species_cry(species_id, national_dex_id)` checks packaged `res://assets/audio/cries/`,
##      then `user://cached_audio/cries/`, and otherwise streams & caches the official PokéAPI `.ogg`
##      cry (latest -> legacy fallback) into `user://cached_audio/cries/<species_id>.ogg`.
##   2. `import_from_local_pif_folder(pif_root_path)` copies `Shiny.*` -> `user://custom_sfx/shiny_sparkle_chime.<ext>`,
##      core battle SFX, cries, and battle BGM from a local Pokémon Infinite Fusion folder into
##      `user://custom_sfx/` and `user://cached_audio/`, then triggers `MesozoicVFXManager.reload_shiny_chime_sfx()`.
##   3. Strictly protects all custom Amber Epoch originals (starters + 16 Original/Fossil Legendaries).

signal cry_synced(species_id: String, local_path: String)
signal pif_folder_imported(summary: Dictionary)

const POKEAPI_CRY_LATEST_FMT := "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/latest/%d.ogg"
const POKEAPI_CRY_LEGACY_FMT := "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/legacy/%d.ogg"

const RES_CRIES_DIR := "res://assets/audio/cries"
const RES_SFX_DIR := "res://assets/audio/sfx"
const USER_CACHED_CRIES_DIR := "user://cached_audio/cries"
const USER_CACHED_BGM_DIR := "user://cached_audio/bgm"
const USER_CUSTOM_SFX_DIR := "user://custom_sfx"
const ORIGINAL_LEGENDARIES_JSON := "res://data/original_legendaries.json"

const AUDIO_EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]
const SHINY_OVERRIDE_FILENAMES: Array[String] = [
	"shiny_sparkle_chime.ogg",
	"shiny_sparkle_chime.mp3",
	"shiny_sparkle_chime.wav",
	"Shiny.ogg",
	"Shiny.mp3",
	"Shiny.wav",
]

const BASE_PROTECTED_ORIGINALS: Array[String] = [
	"kindlony", "pyrodon", "calderex",
	"finnyx", "tidalyx", "spinosurge",
	"cycylo", "verdalo", "tricerock",
	"microrapt", "velorix", "trilobug", "archaoplume", "ankylith", "nautilore",
	"sapshell", "amberglow", "nectaraptor", "resinmaw", "cycadwing", "gildodon",
	"ashenmaw", "monsoodon", "fulgurops", "thalassor", "pteravolt", "cryodon",
	"ignition_fossil", "conduit_fossil", "extinction_fossil",
	"fossil_apex_triassic", "fossil_apex_jurassic", "fossil_apex_cretaceous",
	"fossil_tricore_sovereign", "fossil_triple_apex", "kindle_tri_starter",
	"pyrotitan", "pyrotitan_primal", "zephyrodon", "zephyrodon_primal",
	"kretaclaw", "kretaclaw_primal", "glaciopleur", "fulguiraptor",
	"mireloth", "sylvasaur", "bronzolith", "aetherwing", "ochregeist",
	"ambrix", "chicxulux", "accordia", "accordia_primal",
	"pyrotyrannus", "thalassodon", "terrakylos", "cryopleurodon",
	"ferroceratops", "aetheropteryx", "umbraraptor", "solarchaeon",
	"ignisuchus", "chronosaur", "magmalith",
]

const PIF_CORE_SFX_MAP: Dictionary = {
	"shiny": "shiny_sparkle_chime",
	"pkmn exp full": "pkmn_exp_full",
	"pkmn exp gain": "pkmn_exp_gain",
	"battle damage": "pif_battle_damage",
	"battle damage normal": "pif_battle_damage_normal",
	"battle damage super": "pif_battle_damage_super",
	"battle damage weak": "pif_battle_damage_weak",
	"battle ball throw": "pif_battle_ball_throw",
	"battle throw": "pif_battle_ball_throw",
	"battle ball hit": "pif_battle_ball_hit",
	"battle ball shake": "pif_battle_ball_shake",
	"battle ball drop": "pif_battle_ball_drop",
	"battle catch click": "pif_battle_catch_click",
	"battle recall": "pif_battle_recall",
	"gui sel decision": "pif_gui_sel_decision",
	"gui sel cursor": "pif_gui_sel_cursor",
	"gui sel cancel": "pif_gui_sel_cancel",
	"gui sel buzzer": "pif_gui_sel_buzzer",
	"gui menu open": "pif_gui_menu_open",
	"gui menu close": "pif_gui_menu_close",
}

const PIF_BGM_KEYWORDS: Array[String] = [
	"battle", "wild", "legend", "boss", "champion", "gym", "rival",
	"trainer", "elite", "rocket", "victory", "encounter", "tower",
]

var _protected_originals: Dictionary = {}
var _cry_stream_cache: Dictionary = {}
var _sfx_stream_cache: Dictionary = {}
var _bgm_stream_cache: Dictionary = {}
var _in_flight_cries: Dictionary = {}
var last_import_summary: Dictionary = {}


func _ready() -> void:
	_load_protected_originals()
	_ensure_user_cache_dirs()


func _load_protected_originals() -> void:
	_protected_originals.clear()
	for sid in BASE_PROTECTED_ORIGINALS:
		_protected_originals[_normalize_id(sid)] = true

	if FileAccess.file_exists(ORIGINAL_LEGENDARIES_JSON):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ORIGINAL_LEGENDARIES_JSON))
		if parsed is Dictionary:
			var d := parsed as Dictionary
			for raw_id in d.get("legendary_order", []):
				_protected_originals[_normalize_id(str(raw_id))] = true
			var leg_dict: Variant = d.get("legendaries", {})
			if leg_dict is Dictionary:
				for k in (leg_dict as Dictionary).keys():
					_protected_originals[_normalize_id(str(k))] = true
			var fossils: Variant = d.get("preserved_story_fossil_legendaries", {})
			if fossils is Dictionary:
				for fid in (fossils as Dictionary).get("species_ids", []):
					_protected_originals[_normalize_id(str(fid))] = true
		elif parsed is Array:
			for entry in (parsed as Array):
				if entry is Dictionary and entry.has("species_id"):
					_protected_originals[_normalize_id(str(entry["species_id"]))] = true


func _ensure_user_cache_dirs() -> void:
	for dir_uri in [USER_CACHED_CRIES_DIR, USER_CACHED_BGM_DIR, USER_CUSTOM_SFX_DIR]:
		var abs_dir := ProjectSettings.globalize_path(dir_uri)
		if not DirAccess.dir_exists_absolute(abs_dir):
			DirAccess.make_dir_recursive_absolute(abs_dir)


func _normalize_id(raw: String) -> String:
	var s := raw.strip_edges().to_lower().replace("-", "_").replace(" ", "_")
	var out := ""
	var prev_underscore := false
	for i in range(s.length()):
		var ch := s[i]
		var code := s.unicode_at(i)
		var is_alnum := (code >= 97 and code <= 122) or (code >= 48 and code <= 57)
		if is_alnum:
			out += ch
			prev_underscore = false
		elif ch == "_" and not prev_underscore and not out.is_empty():
			out += "_"
			prev_underscore = true
	return out.trim_suffix("_")


func is_protected_original(species_id: String) -> bool:
	if _protected_originals.is_empty():
		_load_protected_originals()
	return _protected_originals.has(_normalize_id(species_id))


func get_protected_originals() -> PackedStringArray:
	if _protected_originals.is_empty():
		_load_protected_originals()
	var arr: PackedStringArray = []
	for k in _protected_originals.keys():
		arr.append(str(k))
	return arr


func clear_runtime_caches() -> void:
	_cry_stream_cache.clear()
	_sfx_stream_cache.clear()
	_bgm_stream_cache.clear()


func _load_audio_stream_from_path(path: String, loop: bool) -> AudioStream:
	if path.is_empty():
		return null

	# 1. Packaged Godot resource (res://)
	if path.begins_with("res://") and ResourceLoader.exists(path):
		var res := ResourceLoader.load(path) as AudioStream
		if res != null:
			_apply_loop_flag(res, loop)
			return res

	# 2. Direct disk file (user:// or absolute OS path — works post-export!)
	var abs_path := ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	if not FileAccess.file_exists(abs_path):
		return null

	var ext := abs_path.get_extension().to_lower()
	var stream: AudioStream = null
	if ext == "ogg":
		stream = AudioStreamOggVorbis.load_from_file(abs_path)
	elif ext == "mp3":
		var mp3 := AudioStreamMP3.new()
		mp3.data = FileAccess.get_file_as_bytes(abs_path)
		if not mp3.data.is_empty():
			stream = mp3
	elif ext == "wav":
		if ClassDB.class_has_method(&"AudioStreamWAV", &"load_from_file"):
			stream = AudioStreamWAV.load_from_file(abs_path)

	if stream != null:
		_apply_loop_flag(stream, loop)
	return stream


func _apply_loop_flag(stream: AudioStream, loop: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = loop
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED


func get_cached_cry_stream(species_id: String) -> AudioStream:
	## Synchronous lookup: memory cache -> packaged res://assets/audio/cries/ -> user://cached_audio/cries/.
	var sid := _normalize_id(species_id)
	if sid.is_empty():
		return null
	if _cry_stream_cache.has(sid):
		return _cry_stream_cache[sid] as AudioStream

	# Priority 1: Packaged res://assets/audio/cries/<species_id>.{ogg,wav,mp3}
	for ext in AUDIO_EXTENSIONS:
		var res_path := "%s/%s.%s" % [RES_CRIES_DIR, sid, ext]
		var s := _load_audio_stream_from_path(res_path, false)
		if s != null:
			_cry_stream_cache[sid] = s
			return s

	# Priority 2: Runtime-cached user://cached_audio/cries/<species_id>.{ogg,wav,mp3}
	for ext in AUDIO_EXTENSIONS:
		var user_path := "%s/%s.%s" % [USER_CACHED_CRIES_DIR, sid, ext]
		var s := _load_audio_stream_from_path(user_path, false)
		if s != null:
			_cry_stream_cache[sid] = s
			return s

	return null


func ensure_species_cry(species_id: String, national_dex_id: int) -> AudioStream:
	## Checks local packaged cries -> user://cached_audio/cries/ -> downloads from PokéAPI via HTTPRequest
	## (latest/<dex>.ogg with legacy/<dex>.ogg fallback), caches locally, and returns AudioStream.
	var sid := _normalize_id(species_id)
	if sid.is_empty():
		return null

	var existing := get_cached_cry_stream(sid)
	if existing != null:
		return existing

	if national_dex_id <= 0 or is_protected_original(sid):
		return null

	if _in_flight_cries.has(sid):
		return null
	_in_flight_cries[sid] = true
	_ensure_user_cache_dirs()

	var urls: PackedStringArray = PackedStringArray([
		POKEAPI_CRY_LATEST_FMT % national_dex_id,
		POKEAPI_CRY_LEGACY_FMT % national_dex_id,
	])

	var downloaded_bytes := PackedByteArray()
	for url in urls:
		var fetched := await _http_fetch_bytes(url)
		if not fetched.is_empty():
			downloaded_bytes = fetched
			break

	_in_flight_cries.erase(sid)
	if downloaded_bytes.is_empty():
		return null

	var local_uri := "%s/%s.ogg" % [USER_CACHED_CRIES_DIR, sid]
	var abs_local := ProjectSettings.globalize_path(local_uri)
	var f := FileAccess.open(abs_local, FileAccess.WRITE)
	if f == null:
		push_warning("[AssetSyncManager] Could not write cached cry to %s" % abs_local)
		return null
	f.store_buffer(downloaded_bytes)
	f.close()

	var stream := _load_audio_stream_from_path(local_uri, false)
	if stream != null:
		_cry_stream_cache[sid] = stream
		cry_synced.emit(sid, local_uri)
	return stream


func _http_fetch_bytes(url: String, timeout_sec: float = 12.0) -> PackedByteArray:
	if not is_inside_tree():
		return PackedByteArray()
	var http := HTTPRequest.new()
	http.timeout = timeout_sec
	add_child(http)

	var headers := PackedStringArray(["User-Agent: AmberEpochAssetSync/1.0 (+Godot4)"])
	var err := http.request(url, headers)
	if err != OK:
		http.queue_free()
		return PackedByteArray()

	var result: Array = await http.request_completed
	http.queue_free()
	if result.size() < 4:
		return PackedByteArray()

	var req_result: int = int(result[0])
	var response_code: int = int(result[1])
	var body: PackedByteArray = result[3] as PackedByteArray
	if req_result == HTTPRequest.RESULT_SUCCESS and response_code == 200 and not body.is_empty():
		return body
	return PackedByteArray()


func get_runtime_shiny_chime_override_path() -> String:
	## Returns the first existing runtime shiny chime override in <exe_dir>/custom_sfx/ or user://custom_sfx/.
	var candidate_dirs: PackedStringArray = []
	var exe_dir := OS.get_executable_path().get_base_dir()
	if not exe_dir.is_empty():
		candidate_dirs.append(exe_dir.path_join("custom_sfx"))
	var user_dir := ProjectSettings.globalize_path(USER_CUSTOM_SFX_DIR)
	if not user_dir.is_empty() and not candidate_dirs.has(user_dir):
		candidate_dirs.append(user_dir)

	for d in candidate_dirs:
		if not DirAccess.dir_exists_absolute(d):
			continue
		for fname in SHINY_OVERRIDE_FILENAMES:
			var full_p := d.path_join(fname)
			if FileAccess.file_exists(full_p):
				return full_p
	return ""


func get_runtime_custom_sfx_stream(sfx_id: String) -> AudioStream:
	## Resolves runtime-imported SFX from <exe_dir>/custom_sfx/ or user://custom_sfx/ with loop=false.
	var key := _normalize_id(sfx_id)
	if key.is_empty():
		return null
	if _sfx_stream_cache.has(key):
		return _sfx_stream_cache[key] as AudioStream

	var candidate_dirs: PackedStringArray = []
	var exe_dir := OS.get_executable_path().get_base_dir()
	if not exe_dir.is_empty():
		candidate_dirs.append(exe_dir.path_join("custom_sfx"))
	candidate_dirs.append(ProjectSettings.globalize_path(USER_CUSTOM_SFX_DIR))

	for d in candidate_dirs:
		if not DirAccess.dir_exists_absolute(d):
			continue
		for stem in [key, "pif_" + key]:
			for ext in AUDIO_EXTENSIONS:
				var p := d.path_join("%s.%s" % [stem, ext])
				if FileAccess.file_exists(p):
					var s := _load_audio_stream_from_path(p, false)
					if s != null:
						_sfx_stream_cache[key] = s
						return s
	return null


func get_runtime_cached_bgm_stream(track_id: String) -> AudioStream:
	## Resolves runtime-imported BGM from user://cached_audio/bgm/ with loop=true.
	var key := _normalize_id(track_id)
	if key.is_empty():
		return null
	if _bgm_stream_cache.has(key):
		return _bgm_stream_cache[key] as AudioStream

	var bgm_dir := ProjectSettings.globalize_path(USER_CACHED_BGM_DIR)
	if not DirAccess.dir_exists_absolute(bgm_dir):
		return null
	for stem in [key, "pif_" + key]:
		for ext in AUDIO_EXTENSIONS:
			var p := bgm_dir.path_join("%s.%s" % [stem, ext])
			if FileAccess.file_exists(p):
				var s := _load_audio_stream_from_path(p, true)
				if s != null:
					_bgm_stream_cache[key] = s
					return s
	return null


func _copy_file_bytes(src_path: String, dst_path: String) -> bool:
	var data := FileAccess.get_file_as_bytes(src_path)
	if data.is_empty():
		return false
	var f := FileAccess.open(dst_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	return true


func _resolve_pif_sfx_target_stem(stem_lower: String) -> String:
	if PIF_CORE_SFX_MAP.has(stem_lower):
		return str(PIF_CORE_SFX_MAP[stem_lower])
	for pat in PIF_CORE_SFX_MAP.keys():
		var pat_s := str(pat)
		if pat_s != "shiny" and stem_lower.begins_with(pat_s):
			return str(PIF_CORE_SFX_MAP[pat_s])
	return ""


func _is_pif_bgm_candidate(stem_lower: String) -> bool:
	for kw in PIF_BGM_KEYWORDS:
		if stem_lower.contains(kw):
			return true
	return false


func import_from_local_pif_folder(pif_root_path: String, overwrite: bool = true) -> Dictionary:
	## Copies Shiny.*, core battle SFX, cries, and battle BGM from a local Pokémon Infinite Fusion
	## directory into `user://custom_sfx/` and `user://cached_audio/` at runtime (works post-export!),
	## never touching protected Amber Epoch originals, and reloads `MesozoicVFXManager` shiny chime SFX.
	_ensure_user_cache_dirs()
	var summary: Dictionary = {
		"ok": false,
		"pif_root_path": pif_root_path,
		"shiny_chime_imported": false,
		"shiny_chime_path": "",
		"sfx_copied": 0,
		"cries_copied": 0,
		"bgm_copied": 0,
		"skipped_protected": 0,
		"errors": [] as Array[String],
	}

	var root_abs := pif_root_path.strip_edges()
	if root_abs.begins_with("res://") or root_abs.begins_with("user://"):
		root_abs = ProjectSettings.globalize_path(root_abs)
	if root_abs.is_empty() or not DirAccess.dir_exists_absolute(root_abs):
		(summary["errors"] as Array[String]).append("PIF folder does not exist: %s" % pif_root_path)
		last_import_summary = summary
		return summary

	var user_sfx_abs := ProjectSettings.globalize_path(USER_CUSTOM_SFX_DIR)
	var user_cries_abs := ProjectSettings.globalize_path(USER_CACHED_CRIES_DIR)
	var user_bgm_abs := ProjectSettings.globalize_path(USER_CACHED_BGM_DIR)

	# 1. Audio/SE -> user://custom_sfx/ (mapping Shiny.* -> shiny_sparkle_chime.<ext>)
	var se_dir_abs := root_abs.path_join("Audio").path_join("SE")
	if DirAccess.dir_exists_absolute(se_dir_abs):
		var d_se := DirAccess.open(se_dir_abs)
		if d_se != null:
			d_se.list_dir_begin()
			var fname := d_se.get_next()
			while not fname.is_empty():
				if not d_se.current_is_dir():
					var ext := fname.get_extension().to_lower()
					if AUDIO_EXTENSIONS.has(ext):
						var stem_lower := fname.get_basename().strip_edges().to_lower()
						var mapped := _resolve_pif_sfx_target_stem(stem_lower)
						if not mapped.is_empty():
							var src := se_dir_abs.path_join(fname)
							var dst := user_sfx_abs.path_join("%s.%s" % [mapped, ext])
							if overwrite or not FileAccess.file_exists(dst):
								if _copy_file_bytes(src, dst):
									summary["sfx_copied"] = int(summary["sfx_copied"]) + 1
									if mapped == "shiny_sparkle_chime":
										summary["shiny_chime_imported"] = true
										summary["shiny_chime_path"] = dst
				fname = d_se.get_next()
			d_se.list_dir_end()

	# 2. Audio/SE/Cries -> user://cached_audio/cries/ (never overwrite Amber Epoch originals!)
	var cries_dir_abs := se_dir_abs.path_join("Cries")
	if DirAccess.dir_exists_absolute(cries_dir_abs):
		var d_cr := DirAccess.open(cries_dir_abs)
		if d_cr != null:
			d_cr.list_dir_begin()
			var cfile := d_cr.get_next()
			while not cfile.is_empty():
				if not d_cr.current_is_dir():
					var ext := cfile.get_extension().to_lower()
					if AUDIO_EXTENSIONS.has(ext):
						var base := cfile.get_basename().strip_edges()
						if base.to_lower().ends_with("cry"):
							base = base.substr(0, base.length() - 3).strip_edges().trim_suffix("_").trim_suffix("-")
						var species_key := ""
						if base.is_valid_int():
							species_key = "dex_%03d" % int(base)
						else:
							species_key = _normalize_id(base)
						if not species_key.is_empty():
							if is_protected_original(species_key):
								summary["skipped_protected"] = int(summary["skipped_protected"]) + 1
							else:
								var src := cries_dir_abs.path_join(cfile)
								var dst := user_cries_abs.path_join("%s.%s" % [species_key, ext])
								if overwrite or not FileAccess.file_exists(dst):
									if _copy_file_bytes(src, dst):
										summary["cries_copied"] = int(summary["cries_copied"]) + 1
				cfile = d_cr.get_next()
			d_cr.list_dir_end()

	# 3. Audio/BGM -> user://cached_audio/bgm/
	var bgm_dir_abs := root_abs.path_join("Audio").path_join("BGM")
	if DirAccess.dir_exists_absolute(bgm_dir_abs):
		var d_bgm := DirAccess.open(bgm_dir_abs)
		if d_bgm != null:
			d_bgm.list_dir_begin()
			var bfile := d_bgm.get_next()
			while not bfile.is_empty():
				if not d_bgm.current_is_dir():
					var ext := bfile.get_extension().to_lower()
					if AUDIO_EXTENSIONS.has(ext):
						var stem := bfile.get_basename()
						if _is_pif_bgm_candidate(stem.to_lower()):
							var norm := _normalize_id(stem)
							if not norm.is_empty():
								var src := bgm_dir_abs.path_join(bfile)
								var dst := user_bgm_abs.path_join("pif_%s.%s" % [norm, ext])
								if overwrite or not FileAccess.file_exists(dst):
									if _copy_file_bytes(src, dst):
										summary["bgm_copied"] = int(summary["bgm_copied"]) + 1
				bfile = d_bgm.get_next()
			d_bgm.list_dir_end()

	clear_runtime_caches()
	# Trigger immediate reload of shiny chime SFX in MesozoicVFXManager
	MesozoicVFXManager.reload_shiny_chime_sfx()

	summary["ok"] = true
	last_import_summary = summary
	pif_folder_imported.emit(summary)
	return summary
