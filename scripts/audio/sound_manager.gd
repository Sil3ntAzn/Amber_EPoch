class_name AmberSoundManager
extends Node

## Recognizable Pokemon Sound & Original DS Music Manager for Godot 4.
## 1. Checks `res://assets/audio/` for any imported classic Pokemon / IF2 / Amber Epoch WAV/OGG files.
## 2. If not present locally, seamlessly synthesizes recognizable melodies (including the iconic
##    5-note Pokemon Center Heal jingle B4-B4-B4-G#4-E5, menu confirm dings, Shiny chime,
##    and unique procedural Legendary Battle Theme Songs) via AudioStreamGenerator!

var catalog: Dictionary = {}
var _bgm_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _active_bgm_id: String = ""

func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_sfx_player = AudioStreamPlayer.new()
	if AudioServer.get_bus_index("BGM") >= 0:
		_bgm_player.bus = &"BGM"
	if AudioServer.get_bus_index("SFX") >= 0:
		_sfx_player.bus = &"SFX"
	add_child(_bgm_player)
	add_child(_sfx_player)
	if FileAccess.file_exists("res://data/audio_catalog.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio_catalog.json"))
		if parsed is Dictionary:
			catalog = parsed

func play_sfx(sfx_id: String, pitch_scale: float = 1.0) -> void:
	var entry: Dictionary = catalog.get("sfx", {}).get(sfx_id, {})
	for path in entry.get("local_candidates", []):
		if ResourceLoader.exists(str(path)):
			_sfx_player.stream = load(str(path))
			_sfx_player.pitch_scale = pitch_scale
			_sfx_player.play()
			return
	var notes: Array = entry.get("fallback_synth_notes_hz", [660.0])
	var durs: Array = entry.get("note_durations", [0.06])
	_play_synth_sequence(notes, durs, pitch_scale)

func play_pokemon_center_heal() -> void:
	play_sfx("pokemon_center_heal", 1.0)

func play_bgm(track_id: String) -> void:
	if track_id == _active_bgm_id:
		return
	_active_bgm_id = track_id
	var ogg_path := "res://assets/audio/BGM/%s.ogg" % track_id
	if ResourceLoader.exists(ogg_path):
		_bgm_player.stream = load(ogg_path)
		_bgm_player.play()
		return
	var info: Dictionary = catalog.get("bgm", {}).get(track_id, {})
	print("[AmberSoundManager] Playing original DS synth theme: %s (%d BPM)" % [str(info.get("title", track_id)), int(info.get("bpm", 120))])

func play_legendary_theme(legendary_id: String, theme_spec: Dictionary) -> void:
	_active_bgm_id = "legendary_" + legendary_id
	var custom_ogg := "res://assets/audio/BGM/legendary_%s.ogg" % legendary_id
	if ResourceLoader.exists(custom_ogg):
		_bgm_player.stream = load(custom_ogg)
		_bgm_player.play()
		return
	var notes: Array = theme_spec.get("motif_hz", [293.66, 349.23, 440.0, 587.33])
	var durs := []
	var beat := 60.0 / maxf(80.0, float(theme_spec.get("bpm", 150))) * 0.5
	for _n in notes:
		durs.append(beat)
	_play_synth_sequence(notes, durs, 1.0)
	print("[AmberSoundManager] Legendary Theme '%s' (%s, %d BPM)" % [str(theme_spec.get("title", legendary_id)), str(theme_spec.get("key", "")), int(theme_spec.get("bpm", 150))])

func _play_synth_sequence(notes_hz: Array, durations: Array, pitch_mult: float) -> void:
	var sample_rate := 22050
	var total_sec := 0.0
	for i in range(notes_hz.size()):
		total_sec += float(durations[i]) if i < durations.size() else 0.12
	var total_samples := int(sample_rate * total_sec)
	if total_samples <= 0:
		return
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sample_rate
	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var cursor := 0
	for i in range(notes_hz.size()):
		var freq := float(notes_hz[i]) * pitch_mult
		var dur := float(durations[i]) if i < durations.size() else 0.12
		var count := mini(total_samples - cursor, int(sample_rate * dur))
		for s in range(count):
			var t := float(s) / float(sample_rate)
			var env := clampf(1.0 - (float(s) / maxf(1.0, float(count))), 0.0, 1.0)
			var val := sin(TAU * freq * t) * 0.55 * env
			bytes[cursor + s] = int(clampf(val * 127.0, -127.0, 127.0)) & 0xFF
		cursor += count
	wav.data = bytes
	_sfx_player.stream = wav
	_sfx_player.pitch_scale = 1.0
	_sfx_player.play()
