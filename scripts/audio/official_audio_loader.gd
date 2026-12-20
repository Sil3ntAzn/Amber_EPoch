class_name OfficialAudioLoader
extends RefCounted

## Runtime Drop-In & Bundled Audio Stream Loader (res://scripts/audio/official_audio_loader.gd)
##
## Priority order for load_stream(subfolder, base_name):
##   1. user://custom_audio/<subfolder>/<base_name>.(ogg|mp3|wav)  (runtime drop-in override)
##   2. res://assets/audio/<subfolder>/<base_name>.(ogg|mp3|wav)   (bundled project asset)

const EXTENSIONS: PackedStringArray = [".ogg", ".mp3", ".wav"]
const USER_AUDIO_ROOT: String = "user://custom_audio"
const RES_AUDIO_ROOT: String = "res://assets/audio"

static var _user_stream_cache: Dictionary = {}


static func _normalize_base_name(raw_name: String) -> String:
	var clean := raw_name.strip_edges()
	if clean.is_empty():
		return ""
	var lower := clean.to_lower()
	for ext in EXTENSIONS:
		if lower.ends_with(ext):
			return clean.substr(0, clean.length() - ext.length())
	return clean


static func resolve_user_override_path(subfolder: String, base_name: String) -> String:
	var norm := _normalize_base_name(base_name)
	if norm.is_empty():
		return ""
	var sub := subfolder.strip_edges().trim_prefix("/").trim_suffix("/")
	for ext in EXTENSIONS:
		var user_path := "%s/%s/%s%s" % [USER_AUDIO_ROOT, sub, norm, ext] if not sub.is_empty() else "%s/%s%s" % [USER_AUDIO_ROOT, norm, ext]
		if FileAccess.file_exists(user_path):
			return user_path
	return ""


static func resolve_stream_path(subfolder: String, base_name: String) -> String:
	var norm := _normalize_base_name(base_name)
	if norm.is_empty():
		return ""
	var sub := subfolder.strip_edges().trim_prefix("/").trim_suffix("/")
	var subs: Array[String] = [sub]
	if sub == "cries":
		subs.append("cries/pokemon")
	for candidate_sub in subs:
		var user_hit := resolve_user_override_path(candidate_sub, norm)
		if not user_hit.is_empty():
			return user_hit
	for candidate_sub in subs:
		for ext in EXTENSIONS:
			var res_path := "%s/%s/%s%s" % [RES_AUDIO_ROOT, candidate_sub, norm, ext] if not candidate_sub.is_empty() else "%s/%s%s" % [RES_AUDIO_ROOT, norm, ext]
			if ResourceLoader.exists(res_path):
				return res_path
	return ""


static func load_user_override(subfolder: String, base_name: String, loop: bool = false) -> AudioStream:
	var user_path := resolve_user_override_path(subfolder, base_name)
	if user_path.is_empty():
		return null
	var sub := subfolder.strip_edges().trim_prefix("/").trim_suffix("/").to_lower()
	var should_loop := loop or sub == "bgm"
	if _user_stream_cache.has(user_path):
		var cached: Variant = _user_stream_cache[user_path]
		if cached is AudioStream:
			var cs := cached as AudioStream
			_apply_loop(cs, should_loop)
			return cs
	var ext := "." + user_path.get_extension().to_lower()
	var stream := _load_external_audio(user_path, ext, should_loop)
	if stream != null:
		_user_stream_cache[user_path] = stream
	return stream


static func load_stream(subfolder: String, base_name: String, loop: bool = false) -> AudioStream:
	var norm := _normalize_base_name(base_name)
	if norm.is_empty():
		return null

	var sub := subfolder.strip_edges().trim_prefix("/").trim_suffix("/")
	var should_loop := loop or sub.to_lower() == "bgm"
	var subs: Array[String] = [sub]
	if sub == "cries":
		subs.append("cries/pokemon")

	# 1. Check user://custom_audio/<subfolder>/<base_name>.* (runtime drop-in override)
	for candidate_sub in subs:
		var override_stream := load_user_override(candidate_sub, norm, should_loop)
		if override_stream != null:
			return override_stream

	# 2. Check bundled res://assets/audio/<subfolder>/<base_name>.*
	for candidate_sub in subs:
		for ext in EXTENSIONS:
			var res_path := "%s/%s/%s%s" % [RES_AUDIO_ROOT, candidate_sub, norm, ext] if not candidate_sub.is_empty() else "%s/%s%s" % [RES_AUDIO_ROOT, norm, ext]
			if ResourceLoader.exists(res_path):
				var bundled := ResourceLoader.load(res_path) as AudioStream
				if bundled != null:
					_apply_loop(bundled, should_loop)
					return bundled

	return null


static func clear_cache() -> void:
	_user_stream_cache.clear()


static func fetch_cry_async(owner: Node, species_id: String, on_ready: Callable) -> void:
	var norm := _normalize_base_name(species_id).to_lower()
	if norm.is_empty():
		return

	# 1. Try local bundled or cached file first
	var existing := load_stream("cries", norm)
	if existing != null:
		if on_ready.is_valid():
			on_ready.call(existing)
		return

	if not is_instance_valid(owner) or not owner.is_inside_tree():
		return

	# 2. Auto-download from Showdown (.ogg -> .mp3 fallback) into user://custom_audio/cries/
	var cries_dir := "%s/cries" % USER_AUDIO_ROOT
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(cries_dir))
	var clean := norm.replace("_", "").replace("-", "")
	_request_showdown_cry(owner, norm, clean, ".ogg", on_ready)


static func _request_showdown_cry(owner: Node, species_key: String, clean_slug: String, ext: String, on_ready: Callable) -> void:
	if not is_instance_valid(owner) or not owner.is_inside_tree():
		return
	var save_path := "%s/cries/%s%s" % [USER_AUDIO_ROOT, species_key, ext]
	var http := HTTPRequest.new()
	http.timeout = 8.0
	owner.add_child(http)
	http.download_file = save_path
	http.request_completed.connect(func(res: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		if is_instance_valid(http):
			http.queue_free()
		if res == HTTPRequest.RESULT_SUCCESS and code == 200 and FileAccess.file_exists(save_path):
			var stream := _load_external_audio(save_path, ext, false)
			if stream != null:
				_user_stream_cache[save_path] = stream
				if on_ready.is_valid():
					on_ready.call(stream)
				return
		# Remove empty/invalid download file on failure
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
		# Retry Showdown .mp3 mirror if .ogg was unavailable (e.g., Gen 8/9 forms)
		if ext == ".ogg" and is_instance_valid(owner) and owner.is_inside_tree():
			_request_showdown_cry(owner, species_key, clean_slug, ".mp3", on_ready)
	)
	var err := http.request("https://play.pokemonshowdown.com/audio/cries/%s%s" % [clean_slug, ext])
	if err != OK and is_instance_valid(http):
		http.queue_free()


static func _load_external_audio(path: String, ext: String, loop: bool = false) -> AudioStream:
	if not FileAccess.file_exists(path):
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 64:
		return null
	# Reject HTML error pages mistakenly saved as audio files
	if bytes[0] == 60: # '<'
		return null

	var stream: AudioStream = null
	match ext.to_lower():
		".ogg":
			if bytes[0] != 79 or bytes[1] != 103 or bytes[2] != 103 or bytes[3] != 83: # "OggS"
				return null
			stream = AudioStreamOggVorbis.load_from_file(path)
		".mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			stream = mp3
		".wav":
			var parsed_wav := AudioStreamWAV.load_from_file(path)
			if parsed_wav != null:
				stream = parsed_wav
			else:
				var wav := AudioStreamWAV.new()
				wav.data = bytes
				stream = wav

	_apply_loop(stream, loop)
	return stream


static func _apply_loop(stream: AudioStream, loop: bool) -> void:
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = loop
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		if loop and wav.loop_end <= 0 and not wav.data.is_empty():
			var bps: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
			var ch: int = 2 if wav.stereo else 1
			wav.loop_begin = 0
			wav.loop_end = int(wav.data.size() / maxi(1, bps * ch))
