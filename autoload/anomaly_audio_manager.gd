extends Node

## Official Anomaly Audio Drop-In Loader + Authentic Godot AudioEffect DSP Fallback Autoload
## (res://autoload/anomaly_audio_manager.gd).
##
## Drop-in override directories (auto-scanned on boot; supports .ogg / .wav / .mp3):
##  - res://assets/audio/anomalies/cries/<species_id>_<variant>.ogg
##  - res://assets/audio/anomalies/bgm/<variant>_boss.ogg
##  - res://assets/audio/anomalies/sfx/<sfx_name>.ogg
##
## When drop-in files are absent, plays the base cry / procedural anomaly cue through
## dedicated Godot AudioEffect DSP sub-buses routed directly into `Cries` / `SFX` / `BGM`,
## guaranteeing 100% live compatibility with OptionsMenu volume sliders (`Master`/`BGM`/`SFX`/`Cries`).

signal anomaly_cry_played(species_id: String, variant_id: String, used_dropin: bool)
signal anomaly_sfx_played(sfx_name: String, variant_id: String, used_dropin: bool)
signal anomaly_bgm_started(variant_id: String, used_dropin: bool)

const ANOMALY_AUDIO_ROOT: String = "res://assets/audio/anomalies"
const ANOMALY_CRIES_DIR: String = "res://assets/audio/anomalies/cries"
const ANOMALY_BGM_DIR: String = "res://assets/audio/anomalies/bgm"
const ANOMALY_SFX_DIR: String = "res://assets/audio/anomalies/sfx"
const SUPPORTED_EXTS: Array[String] = ["ogg", "wav", "mp3"]

const DSP_BUS_PREFIX: String = "AnomalyCry_"
const SAMPLE_RATE: int = 22050

var discovered_cries: Dictionary = {}
var discovered_bgm: Dictionary = {}
var discovered_sfx: Dictionary = {}
var last_audio_event: Dictionary = {}

var _cry_players: Array[AudioStreamPlayer] = []
var _cry_cursor: int = 0
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _boss_bgm_player: AudioStreamPlayer = null
var _synth_sfx_cache: Dictionary = {}
var _dsp_buses_ready: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_dsp_buses()
	_setup_players()
	scan_dropin_directories()


func get_dsp_bus_name(variant_id: String) -> String:
	var vk := AnomalyVariantDB.sanitize_variant(variant_id)
	if vk.is_empty():
		return "Cries"
	return DSP_BUS_PREFIX + vk


func get_dsp_effect_count(variant_id: String) -> int:
	_ensure_dsp_buses()
	var idx := AudioServer.get_bus_index(get_dsp_bus_name(variant_id))
	if idx < 0:
		return 0
	return AudioServer.get_bus_effect_count(idx)


func get_dsp_bus_parent(variant_id: String) -> String:
	_ensure_dsp_buses()
	var idx := AudioServer.get_bus_index(get_dsp_bus_name(variant_id))
	if idx < 0:
		return ""
	return str(AudioServer.get_bus_send(idx))


func _ensure_parent_bus(bus_name: String, send_to: String = "Master") -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	if AudioServer.get_bus_index(send_to) >= 0:
		AudioServer.set_bus_send(idx, send_to)


func _ensure_dsp_buses() -> void:
	if _dsp_buses_ready:
		return
	_ensure_parent_bus("BGM", "Master")
	_ensure_parent_bus("SFX", "Master")
	_ensure_parent_bus("Cries", "Master")

	# 1. ECLIPSE DSP Bus: -3 semitone pitch shift + dark Chorus + Reverb + subtle Distortion -> Cries
	var ec_bus := _create_or_clear_bus(DSP_BUS_PREFIX + AnomalyVariantDB.VARIANT_ECLIPSE, "Cries")
	var ec_pitch := AudioEffectPitchShift.new()
	ec_pitch.pitch_scale = pow(2.0, -3.0 / 12.0) # Exact -3 semitones (~0.8409)
	AudioServer.add_bus_effect(ec_bus, ec_pitch)
	var ec_chorus := AudioEffectChorus.new()
	ec_chorus.voice_count = 3
	ec_chorus.wet = 0.42
	AudioServer.add_bus_effect(ec_bus, ec_chorus)
	var ec_rev := AudioEffectReverb.new()
	ec_rev.room_size = 0.72
	ec_rev.damping = 0.42
	ec_rev.wet = 0.34
	AudioServer.add_bus_effect(ec_bus, ec_rev)
	var ec_dist := AudioEffectDistortion.new()
	ec_dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
	ec_dist.drive = 0.22
	AudioServer.add_bus_effect(ec_bus, ec_dist)

	# 2. PRIMAL_RIFT DSP Bus: Deep sub-bass rumble EQ + Temporal Echo Delay -> Cries
	var pr_bus := _create_or_clear_bus(DSP_BUS_PREFIX + AnomalyVariantDB.VARIANT_PRIMAL_RIFT, "Cries")
	var pr_eq := AudioEffectEQ6.new()
	pr_eq.set_band_gain_db(0, 6.5)  # 32 Hz sub-bass rumble
	pr_eq.set_band_gain_db(1, 4.5)  # 100 Hz tectonic body
	pr_eq.set_band_gain_db(4, -2.0)
	AudioServer.add_bus_effect(pr_bus, pr_eq)
	var pr_delay := AudioEffectDelay.new()
	pr_delay.tap1_active = true
	pr_delay.tap1_delay_ms = 145.0
	pr_delay.tap1_level_db = -5.5
	pr_delay.tap2_active = true
	pr_delay.tap2_delay_ms = 290.0
	pr_delay.tap2_level_db = -10.0
	pr_delay.feedback_active = true
	pr_delay.feedback_delay_ms = 190.0
	pr_delay.feedback_level_db = -9.0
	AudioServer.add_bus_effect(pr_bus, pr_delay)
	var pr_rev := AudioEffectReverb.new()
	pr_rev.room_size = 0.68
	pr_rev.wet = 0.28
	AudioServer.add_bus_effect(pr_bus, pr_rev)

	# 3. ARMORED DSP Bus: Metallic Bandpass Resonance + Ring-Mod Chorus -> Cries
	var ar_bus := _create_or_clear_bus(DSP_BUS_PREFIX + AnomalyVariantDB.VARIANT_ARMORED, "Cries")
	var ar_bp := AudioEffectBandPassFilter.new()
	ar_bp.cutoff_hz = 1180.0
	ar_bp.resonance = 0.72
	AudioServer.add_bus_effect(ar_bus, ar_bp)
	var ar_ring := AudioEffectChorus.new()
	ar_ring.voice_count = 2
	ar_ring.wet = 0.55
	AudioServer.add_bus_effect(ar_bus, ar_ring)
	var ar_rev := AudioEffectReverb.new()
	ar_rev.room_size = 0.42
	ar_rev.wet = 0.22
	AudioServer.add_bus_effect(ar_bus, ar_rev)

	# 4. CRYSTAL DSP Bus: Shimmering high-pitched glass/chime harmonics -> Cries
	var cr_bus := _create_or_clear_bus(DSP_BUS_PREFIX + AnomalyVariantDB.VARIANT_CRYSTAL, "Cries")
	var cr_pitch := AudioEffectPitchShift.new()
	cr_pitch.pitch_scale = 1.24
	AudioServer.add_bus_effect(cr_bus, cr_pitch)
	var cr_rev := AudioEffectReverb.new()
	cr_rev.room_size = 0.82
	cr_rev.damping = 0.14
	cr_rev.wet = 0.44
	AudioServer.add_bus_effect(cr_bus, cr_rev)

	# 5. UNIQUE_MORPH DSP Bus: Warm resonant companion shimmer -> Cries
	var um_bus := _create_or_clear_bus(DSP_BUS_PREFIX + AnomalyVariantDB.VARIANT_UNIQUE_MORPH, "Cries")
	var um_chorus := AudioEffectChorus.new()
	um_chorus.voice_count = 2
	um_chorus.wet = 0.26
	AudioServer.add_bus_effect(um_bus, um_chorus)
	var um_rev := AudioEffectReverb.new()
	um_rev.room_size = 0.45
	um_rev.wet = 0.20
	AudioServer.add_bus_effect(um_bus, um_rev)

	_dsp_buses_ready = true


func _create_or_clear_bus(bus_name: String, parent_bus: String) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
	else:
		while AudioServer.get_bus_effect_count(idx) > 0:
			AudioServer.remove_bus_effect(idx, 0)
	AudioServer.set_bus_send(idx, parent_bus)
	return idx


func _setup_players() -> void:
	if _cry_players.is_empty():
		for i in range(4):
			var p := AudioStreamPlayer.new()
			p.name = "AnomalyCryPlayer_%d" % i
			p.bus = &"Cries"
			add_child(p)
			_cry_players.append(p)
	if _sfx_players.is_empty():
		for i in range(6):
			var s := AudioStreamPlayer.new()
			s.name = "AnomalySFXPlayer_%d" % i
			s.bus = &"SFX"
			add_child(s)
			_sfx_players.append(s)
	if not is_instance_valid(_boss_bgm_player):
		_boss_bgm_player = AudioStreamPlayer.new()
		_boss_bgm_player.name = "AnomalyBossBGMPlayer"
		_boss_bgm_player.bus = &"BGM"
		add_child(_boss_bgm_player)


func scan_dropin_directories() -> Dictionary:
	discovered_cries.clear()
	discovered_bgm.clear()
	discovered_sfx.clear()
	_scan_dir_into(ANOMALY_CRIES_DIR, discovered_cries)
	_scan_dir_into(ANOMALY_BGM_DIR, discovered_bgm)
	_scan_dir_into(ANOMALY_SFX_DIR, discovered_sfx)
	return {
		"cries": discovered_cries.size(),
		"bgm": discovered_bgm.size(),
		"sfx": discovered_sfx.size(),
	}


func _scan_dir_into(dir_path: String, target: Dictionary) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var fn := d.get_next()
	while not fn.is_empty():
		if not d.current_is_dir() and not fn.begins_with("."):
			var ext := fn.get_extension().to_lower()
			if SUPPORTED_EXTS.has(ext):
				var key := fn.get_basename().to_lower()
				if not target.has(key):
					target[key] = "%s/%s" % [dir_path, fn]
		fn = d.get_next()
	d.list_dir_end()


func _load_dropin_stream(path: String) -> AudioStream:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is AudioStream:
			return res as AudioStream
	if FileAccess.file_exists(path):
		var ext := path.get_extension().to_lower()
		if ext == "ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		elif ext == "wav":
			return AudioStreamWAV.load_from_file(path)
	return null


func play_anomaly_cry(species_id: String, variant_id: String, pitch_override: float = 1.0) -> AudioStreamPlayer:
	## Plays custom drop-in `anomalies/cries/<species_id>_<variant>.ogg` if present,
	## otherwise routes the species cry through the variant's authentic Godot AudioEffect DSP bus!
	_ensure_dsp_buses()
	_setup_players()
	var sp := species_id.strip_edges().to_lower()
	if sp.is_empty():
		sp = "kindlony"
	var vk := AnomalyVariantDB.sanitize_variant(variant_id)
	if vk.is_empty():
		if AudioManager != null:
			return AudioManager.play_cry(sp, pitch_override)
		return null

	var dropin_key := "%s_%s" % [sp, vk.to_lower()]
	var dropin_path := str(discovered_cries.get(dropin_key, ""))
	var used_dropin := false
	var stream: AudioStream = null
	if not dropin_path.is_empty():
		stream = _load_dropin_stream(dropin_path)
		used_dropin = (stream != null)

	if stream == null and AudioManager != null and AudioManager.has_method("_resolve_cry_stream"):
		stream = AudioManager.call("_resolve_cry_stream", sp) as AudioStream
	if stream == null:
		stream = _get_or_synth_sfx("eclipse_aura" if vk == AnomalyVariantDB.VARIANT_ECLIPSE else "crystal_chime")

	var player := _cry_players[_cry_cursor % _cry_players.size()]
	_cry_cursor += 1
	player.bus = StringName("Cries" if used_dropin else get_dsp_bus_name(vk))
	player.stream = stream
	player.volume_db = -1.5
	var base_p := clampf(pitch_override, 0.5, 2.0)
	if not used_dropin and vk == AnomalyVariantDB.VARIANT_PRIMAL_RIFT:
		base_p *= 0.88
	player.pitch_scale = base_p
	player.play()

	# Layer subtle complementary metallic clank / crystal chime accent on DSP fallback!
	if not used_dropin:
		if vk == AnomalyVariantDB.VARIANT_ARMORED:
			play_anomaly_sfx("armor_clank", vk, -5.0)
		elif vk == AnomalyVariantDB.VARIANT_CRYSTAL:
			play_anomaly_sfx("crystal_chime", vk, -4.5)

	last_audio_event = {
		"type": "cry",
		"species_id": sp,
		"variant": vk,
		"bus": str(player.bus),
		"used_dropin": used_dropin,
		"parent_bus": "Cries" if used_dropin else get_dsp_bus_parent(vk),
		"dsp_effects": 0 if used_dropin else get_dsp_effect_count(vk),
	}
	anomaly_cry_played.emit(sp, vk, used_dropin)
	return player


func play_anomaly_sfx(sfx_name: String, variant_id: String = "", volume_db_offset: float = 0.0) -> AudioStreamPlayer:
	## Plays custom drop-in `anomalies/sfx/<sfx_name>.ogg` if present, else authentic synthesized SFX on `SFX` bus!
	_ensure_dsp_buses()
	_setup_players()
	var key := sfx_name.strip_edges().to_lower()
	var dropin_path := str(discovered_sfx.get(key, ""))
	var used_dropin := false
	var stream: AudioStream = null
	if not dropin_path.is_empty():
		stream = _load_dropin_stream(dropin_path)
		used_dropin = (stream != null)
	if stream == null:
		stream = _get_or_synth_sfx(key)
	if stream == null:
		return null

	var player := _sfx_players[_sfx_cursor % _sfx_players.size()]
	_sfx_cursor += 1
	player.bus = &"SFX"
	player.stream = stream
	player.volume_db = -2.5 + volume_db_offset
	player.pitch_scale = 1.0
	player.play()

	last_audio_event = {
		"type": "sfx",
		"sfx_name": key,
		"variant": AnomalyVariantDB.sanitize_variant(variant_id),
		"bus": "SFX",
		"used_dropin": used_dropin,
	}
	anomaly_sfx_played.emit(key, AnomalyVariantDB.sanitize_variant(variant_id), used_dropin)
	return player


func play_anomaly_boss_bgm(variant_id: String) -> bool:
	## Overrides Battle BGM with `anomalies/bgm/<variant>_boss.ogg` if present on disk;
	## otherwise falls back cleanly to AudioManager's legendary/boss battle track!
	_ensure_dsp_buses()
	_setup_players()
	var vk := AnomalyVariantDB.sanitize_variant(variant_id)
	if vk.is_empty():
		return false
	var key := "%s_boss" % vk.to_lower()
	var dropin_path := str(discovered_bgm.get(key, ""))
	var used_dropin := false
	if not dropin_path.is_empty():
		var stream := _load_dropin_stream(dropin_path)
		if stream != null:
			if AudioManager != null and AudioManager.has_method("fade_out_bgm"):
				AudioManager.fade_out_bgm(0.25)
			_boss_bgm_player.bus = &"BGM"
			_boss_bgm_player.stream = stream
			_boss_bgm_player.volume_db = -3.0
			_boss_bgm_player.play()
			used_dropin = true
	if not used_dropin and AudioManager != null:
		var fallback_track := "battle_legendary"
		if vk == AnomalyVariantDB.VARIANT_ARMORED:
			fallback_track = "battle_syndicate"
		AudioManager.play_bgm(fallback_track, 0.35)

	last_audio_event = {
		"type": "bgm",
		"variant": vk,
		"bus": "BGM",
		"used_dropin": used_dropin,
	}
	anomaly_bgm_started.emit(vk, used_dropin)
	return true


func stop_anomaly_boss_bgm() -> void:
	if is_instance_valid(_boss_bgm_player) and _boss_bgm_player.playing:
		_boss_bgm_player.stop()


func _get_or_synth_sfx(sfx_name: String) -> AudioStreamWAV:
	if _synth_sfx_cache.has(sfx_name):
		return _synth_sfx_cache[sfx_name] as AudioStreamWAV
	var wav := _build_procedural_sfx_wav(sfx_name)
	_synth_sfx_cache[sfx_name] = wav
	return wav


func _build_procedural_sfx_wav(sfx_name: String) -> AudioStreamWAV:
	## Deterministic PCM16 fallback cues matching each spin-off anomaly's authentic sonic signature!
	var dur := 0.42
	match sfx_name:
		"aura_reader_lock": dur = 0.52
		"purify_chime": dur = 0.85
		"temporal_ripple": dur = 0.68
		"rift_fracture": dur = 0.56
		"armor_clank", "armor_guard": dur = 0.36
		"crystal_chime", "crystal_resist": dur = 0.52
		"eclipse_aura": dur = 0.55
		_: dur = 0.40

	var frames := int(float(SAMPLE_RATE) * dur)
	var data := PackedByteArray()
	data.resize(frames * 2)

	for i in range(frames):
		var t := float(i) / float(SAMPLE_RATE)
		var env := 1.0
		var sample := 0.0
		match sfx_name:
			"aura_reader_lock":
				# Crisp XD Aura Reader dual visor lock-on ping + sweep
				var b1 := 1.0 if t < 0.14 else 0.0
				var b2 := 1.0 if (t >= 0.18 and t < 0.48) else 0.0
				var f1 := 1320.0 + t * 900.0
				var f2 := 1760.0 + sin(t * 48.0) * 18.0
				var e1 := clampf(1.0 - t / 0.15, 0.0, 1.0)
				var e2 := clampf(1.0 - (t - 0.18) / 0.32, 0.0, 1.0)
				sample = (sin(TAU * f1 * t) * 0.42 * b1 * e1) + ((sin(TAU * f2 * t) * 0.36 + sin(TAU * f2 * 1.5 * t) * 0.16) * b2 * e2)
			"purify_chime":
				# Radiant golden Purification Chamber ascending harmonic chord (C5-E5-G5-C6)
				var n1 := sin(TAU * 523.25 * t) * clampf(1.0 - t * 1.2, 0.0, 1.0)
				var n2 := sin(TAU * 659.25 * maxf(0.0, t - 0.10)) * (1.0 if t > 0.10 else 0.0) * clampf(1.0 - (t - 0.10) * 1.2, 0.0, 1.0)
				var n3 := sin(TAU * 783.99 * maxf(0.0, t - 0.20)) * (1.0 if t > 0.20 else 0.0) * clampf(1.0 - (t - 0.20) * 1.2, 0.0, 1.0)
				var n4 := sin(TAU * 1046.50 * maxf(0.0, t - 0.30)) * (1.0 if t > 0.30 else 0.0) * clampf(1.0 - (t - 0.30) * 1.5, 0.0, 1.0)
				sample = (n1 + n2 + n3 + n4) * 0.24
			"temporal_ripple":
				# Primal Dialga resonant clock-bell chime + descending time-dilation sub-sweep
				env = exp(-t * 3.8)
				var bell := sin(TAU * 440.0 * t) * 0.34 + sin(TAU * 880.0 * t) * 0.20 + sin(TAU * 1318.5 * t) * 0.12
				var sub := sin(TAU * lerpf(145.0, 46.0, clampf(t / dur, 0.0, 1.0)) * t) * 0.38
				sample = (bell + sub) * env
			"rift_fracture":
				# Tectonic sub-bass crack + molten amber metallic ring
				env = exp(-t * 4.5)
				var crack := sin(TAU * lerpf(110.0, 38.0, t / dur) * t) * 0.55
				var hiss := sin(TAU * 680.0 * t + sin(TAU * 92.0 * t) * 3.2) * 0.22
				sample = (crack + hiss) * env
			"armor_clank", "armor_guard":
				# Heavy steel Suppressor Plate clamp + metallic inharmonic partials
				env = exp(-t * 9.5)
				var m1 := sin(TAU * 520.0 * t) * 0.32
				var m2 := sin(TAU * 1385.0 * t) * 0.28
				var m3 := sin(TAU * 2240.0 * t) * 0.22
				var impact := sin(TAU * 140.0 * t) * exp(-t * 28.0) * 0.48
				sample = (m1 + m2 + m3) * env + impact
			"crystal_chime", "crystal_resist":
				# Shimmering Crystal Onix glass harmonics (high pure crystalline partials)
				env = exp(-t * 4.8)
				var c1 := sin(TAU * 1568.0 * t) * 0.26
				var c2 := sin(TAU * 2349.3 * t) * 0.22
				var c3 := sin(TAU * 3136.0 * t) * 0.16
				var c4 := sin(TAU * 4186.0 * t) * exp(-t * 9.0) * 0.12
				sample = (c1 + c2 + c3 + c4) * env
			"eclipse_aura":
				# Dark hollow obsidian-violet rumble + eerie warble
				env = sin(clampf(t / dur, 0.0, 1.0) * PI)
				var low := sin(TAU * (82.0 + sin(t * 14.0) * 8.0) * t) * 0.45
				var mid := sin(TAU * 246.9 * t + sin(t * 22.0) * 1.8) * 0.24
				sample = (low + mid) * env
			_:
				env = exp(-t * 5.0)
				sample = (sin(TAU * 880.0 * t) * 0.30 + sin(TAU * 1320.0 * t) * 0.18) * env

		var pcm := clampi(int(round(clampf(sample, -0.95, 0.95) * 32767.0)), -32768, 32767)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
