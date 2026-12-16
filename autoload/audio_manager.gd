extends Node

## BW2-Style Dynamic Audio, BGM Crossfade & External Audio Auto-Loader Autoload
## (res://autoload/audio_manager.gd)
##
## Priority Override Layer: Custom File on Disk -> Exported Path Registry -> Procedural Synth Fallback
## Auto-discovers .ogg / .wav / .mp3 assets from:
##  - res://assets/audio/bgm/      (zone themes, battle themes, bgm_warden_final, bgm_champion_vex)
##  - res://assets/audio/sfx/      (classic UI, overworld, battle & capture cues)
##  - res://assets/audio/jingles/  (short fanfares that duck/pause BGM)
##  - res://assets/audio/cries/    (species cries named <species_id>.wav/.ogg/.mp3)

signal bgm_changed(track_id: String)
signal bgm_faded_out
signal battle_intensity_changed(mode: String)
signal low_hp_alert_changed(active: bool)
signal jingle_started(jingle_id: String)
signal jingle_finished(jingle_id: String)
signal audio_catalog_scanned(counts: Dictionary)
signal cry_played(cry_mode: String, species_ids: Array[String])

const AUDIO_ROOT: String = "res://assets/audio"
const BGM_DIR: String = "res://assets/audio/bgm"
const SFX_DIR: String = "res://assets/audio/sfx"
const JINGLES_DIR: String = "res://assets/audio/jingles"
const CRIES_DIR: String = "res://assets/audio/cries"
const SUPPORTED_EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]

const SFX_POOL_SIZE: int = 10
const FUSION_HEAD_PITCH: float = 1.06
const FUSION_BODY_PITCH: float = 0.90
const FUSION_BODY_DELAY_SEC: float = 0.06
const TRIPLE_CHORUS_DELAYS: Array[float] = [0.0, 0.05, 0.10]
const TRIPLE_CHORUS_PITCHES: Array[float] = [1.06, 0.98, 0.88]
const TRIPLE_APEX_DB_BOOST: float = 1.5
const MUTE_DB: float = -40.0
const NORMAL_BGM_DB: float = 0.0
const DUCKED_BGM_DB: float = -18.0
const INTENSITY_LAYER_DB: float = -3.0
const FINAL_CREATURE_PITCH_FALLBACK: float = 1.06
const LOW_HP_PULSE_INTERVAL_SEC: float = 1.15

const PAUSE_BGM_JINGLES: Array[String] = ["heal_jingle", "badge_get"]

const CLASSIC_SFX_IDS: Array[String] = [
	# UI & Overworld
	"ui_confirm", "ui_cancel", "ui_cursor", "ui_select",
	"wall_bump", "door_slide", "ledge_hop", "exclamation_alert", "pc_boot",
	# Battle & Capture
	"hit_normal", "hit_super_effective", "hit_not_very_effective",
	"faint_drop", "stat_up", "stat_down",
	"orb_throw", "orb_bounce", "orb_shake", "orb_click", "low_hp_beep",
	# Paleo-Tech & Conduit cues
	"hit", "parry", "sonic_ring", "heal", "orb_pop", "glitch",
	"conduit_recall", "conduit_arrive", "blackout_alarm",
	"intensity_stinger", "low_hp_pulse",
]

const CLASSIC_JINGLE_IDS: Array[String] = [
	"heal_jingle",
	"level_up",
	"item_get",
	"badge_get",
	"catch_success",
	"evolution_complete",
]

@export_group("BGM Track Registry (Optional explicit overrides)")
@export var bgm_track_paths: Dictionary = {
	"title": "res://assets/audio/bgm/title_theme.ogg",
	"basalt_haven": "res://assets/audio/bgm/basalt_haven.ogg",
	"valencius_lab": "res://assets/audio/bgm/valencius_lab.ogg",
	"sparkcrag_city": "res://assets/audio/bgm/sparkcrag_city.ogg",
	"caldera_flats": "res://assets/audio/bgm/caldera_flats.ogg",
	"fernwood_canopy": "res://assets/audio/bgm/fernwood_canopy.ogg",
	"storm_glass_lattice": "res://assets/audio/bgm/storm_glass_lattice.ogg",
	"amber_preserve": "res://assets/audio/bgm/amber_preserve.ogg",
	"hidden_grotto": "res://assets/audio/bgm/hidden_grotto.ogg",
	"epoch_citadel": "res://assets/audio/bgm/epoch_citadel.ogg",
	"bgm_amber_arcade": "res://assets/audio/bgm/bgm_amber_arcade.ogg",
	"battle_wild": "res://assets/audio/bgm/battle_wild.ogg",
	"battle_trainer": "res://assets/audio/bgm/battle_trainer.ogg",
	"battle_apex_warden": "res://assets/audio/bgm/battle_apex_warden.ogg",
	"battle_syndicate": "res://assets/audio/bgm/battle_syndicate.ogg",
	"battle_legendary": "res://assets/audio/bgm/battle_legendary.ogg",
	"battle_champion": "res://assets/audio/bgm/battle_champion.ogg",
	"bgm_champion_vex": "res://assets/audio/bgm/bgm_champion_vex.ogg",
	"bgm_warden_final": "res://assets/audio/bgm/bgm_warden_final.ogg",
	"battle_final_creature": "res://assets/audio/bgm/battle_final_creature.ogg",
}

@export_group("Final-Creature Intensity Stems (Optional synchronized layers)")
@export var bgm_intensity_paths: Dictionary = {
	"battle_apex_warden": "res://assets/audio/bgm/battle_apex_warden_final_layer.ogg",
	"battle_syndicate": "res://assets/audio/bgm/battle_syndicate_final_layer.ogg",
	"battle_champion": "res://assets/audio/bgm/battle_champion_final_layer.ogg",
	"bgm_champion_vex": "res://assets/audio/bgm/bgm_champion_vex_final_layer.ogg",
}

@export_group("SFX Registry (Optional explicit overrides)")
@export var sfx_paths: Dictionary = {
	# Classic UI & Overworld
	"ui_confirm": "res://assets/audio/sfx/ui_confirm.wav",
	"ui_cancel": "res://assets/audio/sfx/ui_cancel.wav",
	"ui_cursor": "res://assets/audio/sfx/ui_cursor.wav",
	"ui_select": "res://assets/audio/sfx/ui_select.wav",
	"wall_bump": "res://assets/audio/sfx/wall_bump.wav",
	"door_slide": "res://assets/audio/sfx/door_slide.wav",
	"ledge_hop": "res://assets/audio/sfx/ledge_hop.wav",
	"exclamation_alert": "res://assets/audio/sfx/exclamation_alert.wav",
	"pc_boot": "res://assets/audio/sfx/pc_boot.wav",
	# Classic Battle & Capture
	"hit_normal": "res://assets/audio/sfx/hit_normal.wav",
	"hit_super_effective": "res://assets/audio/sfx/hit_super_effective.wav",
	"hit_not_very_effective": "res://assets/audio/sfx/hit_not_very_effective.wav",
	"faint_drop": "res://assets/audio/sfx/faint_drop.wav",
	"stat_up": "res://assets/audio/sfx/stat_up.wav",
	"stat_down": "res://assets/audio/sfx/stat_down.wav",
	"orb_throw": "res://assets/audio/sfx/orb_throw.wav",
	"orb_bounce": "res://assets/audio/sfx/orb_bounce.wav",
	"orb_shake": "res://assets/audio/sfx/orb_shake.wav",
	"orb_click": "res://assets/audio/sfx/orb_click.wav",
	"low_hp_beep": "res://assets/audio/sfx/low_hp_beep.wav",
	# Paleo-Tech & Conduit Cues
	"hit": "res://assets/audio/sfx/hit.wav",
	"parry": "res://assets/audio/sfx/parry.wav",
	"sonic_ring": "res://assets/audio/sfx/sonic_ring.wav",
	"heal": "res://assets/audio/sfx/heal.wav",
	"orb_pop": "res://assets/audio/sfx/orb_pop.wav",
	"glitch": "res://assets/audio/sfx/glitch.wav",
	"conduit_recall": "res://assets/audio/sfx/conduit_recall.wav",
	"conduit_arrive": "res://assets/audio/sfx/conduit_arrive.wav",
	"blackout_alarm": "res://assets/audio/sfx/blackout_alarm.wav",
	"intensity_stinger": "res://assets/audio/sfx/intensity_stinger.wav",
	"low_hp_pulse": "res://assets/audio/sfx/low_hp_pulse.wav",
}

@export_group("Jingle Registry (Optional explicit overrides)")
@export var jingle_paths: Dictionary = {
	"heal_jingle": "res://assets/audio/jingles/heal_jingle.ogg",
	"level_up": "res://assets/audio/jingles/level_up.ogg",
	"item_get": "res://assets/audio/jingles/item_get.ogg",
	"badge_get": "res://assets/audio/jingles/badge_get.ogg",
	"catch_success": "res://assets/audio/jingles/catch_success.ogg",
	"evolution_complete": "res://assets/audio/jingles/evolution_complete.ogg",
}

var current_track_id: String = ""
var current_intensity_mode: String = "normal"
var low_hp_alert_active: bool = false
var is_jingle_playing: bool = false
var active_jingle_id: String = ""
var is_bgm_ducked: bool = false
var last_cry_info: Dictionary = {}

# Auto-discovered external audio maps: id -> "res://assets/audio/<cat>/<file>.<ext>"
var discovered_bgm: Dictionary = {}
var discovered_sfx: Dictionary = {}
var discovered_jingles: Dictionary = {}
var discovered_cries: Dictionary = {}

var _bgm_deck_a: AudioStreamPlayer = null
var _bgm_deck_b: AudioStreamPlayer = null
var _bgm_intensity_layer: AudioStreamPlayer = null
var _jingle_player: AudioStreamPlayer = null
var _active_deck_is_a: bool = true

var _crossfade_tween: Tween = null
var _intensity_tween: Tween = null
var _duck_tween: Tween = null
var _bgm_paused_for_jingle: bool = false
var _track_bookmarks: Dictionary = {}
var _bookmarked_overworld_track_id: String = ""

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _low_hp_timer: float = 0.0

var _loaded_stream_cache: Dictionary = {}
var _procedural_bgm_cache: Dictionary = {}
var _procedural_sfx_cache: Dictionary = {}
var _procedural_jingle_cache: Dictionary = {}
var _procedural_cry_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_setup_bgm_decks()
	_setup_jingle_player()
	_setup_sfx_pool()
	rescan_audio_folders()
	_sync_volumes_from_settings()
	if TrainerSettings != null and not TrainerSettings.settings_changed.is_connected(_sync_volumes_from_settings):
		TrainerSettings.settings_changed.connect(_sync_volumes_from_settings)


func _exit_tree() -> void:
	if TrainerSettings != null and TrainerSettings.settings_changed.is_connected(_sync_volumes_from_settings):
		TrainerSettings.settings_changed.disconnect(_sync_volumes_from_settings)
	stop_all_audio(true)


func stop_all_audio(clear_caches: bool = false) -> void:
	if is_instance_valid(_crossfade_tween):
		_crossfade_tween.kill()
	if is_instance_valid(_intensity_tween):
		_intensity_tween.kill()
	if is_instance_valid(_duck_tween):
		_duck_tween.kill()
	set_low_hp_alert(false)
	is_jingle_playing = false
	active_jingle_id = ""
	is_bgm_ducked = false
	_bgm_paused_for_jingle = false
	current_track_id = ""
	for p in [_bgm_deck_a, _bgm_deck_b, _bgm_intensity_layer, _jingle_player]:
		if is_instance_valid(p):
			p.stream_paused = false
			p.stop()
			p.stream = null
	for sp in _sfx_pool:
		if is_instance_valid(sp):
			sp.stop()
			sp.stream = null
	if clear_caches:
		_procedural_bgm_cache.clear()
		_procedural_sfx_cache.clear()
		_procedural_cry_cache.clear()
		_procedural_jingle_cache.clear()
		_loaded_stream_cache.clear()


func _ensure_audio_buses() -> void:
	for bus_name in ["BGM", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var new_idx: int = AudioServer.bus_count
			AudioServer.add_bus(new_idx)
			AudioServer.set_bus_name(new_idx, bus_name)
			AudioServer.set_bus_send(new_idx, "Master")


func _sync_volumes_from_settings() -> void:
	_ensure_audio_buses()
	if TrainerSettings != null:
		TrainerSettings.apply_audio_settings()


func _setup_bgm_decks() -> void:
	_bgm_deck_a = AudioStreamPlayer.new()
	_bgm_deck_a.name = "BGMDeckA"
	_bgm_deck_a.bus = &"BGM"
	_bgm_deck_a.volume_db = MUTE_DB
	_bgm_deck_a.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_deck_a)

	_bgm_deck_b = AudioStreamPlayer.new()
	_bgm_deck_b.name = "BGMDeckB"
	_bgm_deck_b.bus = &"BGM"
	_bgm_deck_b.volume_db = MUTE_DB
	_bgm_deck_b.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_deck_b)

	_bgm_intensity_layer = AudioStreamPlayer.new()
	_bgm_intensity_layer.name = "BGMIntensityLayer"
	_bgm_intensity_layer.bus = &"BGM"
	_bgm_intensity_layer.volume_db = MUTE_DB
	_bgm_intensity_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_intensity_layer)


func _setup_jingle_player() -> void:
	_jingle_player = AudioStreamPlayer.new()
	_jingle_player.name = "JinglePlayer"
	_jingle_player.bus = &"SFX"
	_jingle_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_jingle_player.finished.connect(_on_jingle_finished)
	add_child(_jingle_player)


func _setup_sfx_pool() -> void:
	_sfx_pool.clear()
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPool_%d" % i
		p.bus = &"SFX"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_pool.append(p)


# ==============================================================================
# Auto-Discovery Folder Scanner (Custom File -> Procedural Fallback)
# ==============================================================================

func rescan_audio_folders(
	bgm_dir: String = BGM_DIR,
	sfx_dir: String = SFX_DIR,
	jingles_dir: String = JINGLES_DIR,
	cries_dir: String = CRIES_DIR
) -> Dictionary:
	discovered_bgm = _scan_audio_folder(bgm_dir)
	discovered_sfx = _scan_audio_folder(sfx_dir)
	discovered_jingles = _scan_audio_folder(jingles_dir)
	discovered_cries = _scan_audio_folder(cries_dir)
	_loaded_stream_cache.clear()

	var counts: Dictionary = {
		"bgm": discovered_bgm.size(),
		"sfx": discovered_sfx.size(),
		"jingles": discovered_jingles.size(),
		"cries": discovered_cries.size(),
	}
	audio_catalog_scanned.emit(counts)
	return counts


func _scan_audio_folder(dir_path: String) -> Dictionary:
	var result: Dictionary = {}
	if dir_path.strip_edges().is_empty():
		return result
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return result

	var norm_dir: String = dir_path.trim_suffix("/")
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and not fname.begins_with("."):
			var clean_name: String = fname
			if clean_name.ends_with(".remap"):
				clean_name = clean_name.trim_suffix(".remap")
			elif clean_name.ends_with(".import"):
				clean_name = clean_name.trim_suffix(".import")
			var ext: String = clean_name.get_extension().to_lower()
			if SUPPORTED_EXTENSIONS.has(ext):
				var id: String = clean_name.get_basename().strip_edges().to_lower()
				var full_path: String = "%s/%s" % [norm_dir, clean_name]
				if not id.is_empty():
					# Prefer .ogg > .wav > .mp3 if multiple extensions share the same ID
					if not result.has(id) or _ext_priority(ext) < _ext_priority(str(result[id]).get_extension().to_lower()):
						result[id] = full_path
		fname = dir.get_next()
	dir.list_dir_end()
	return result


func _ext_priority(ext: String) -> int:
	match ext.to_lower():
		"ogg":
			return 0
		"wav":
			return 1
		"mp3":
			return 2
		_:
			return 9


func has_external_audio(category: String, id: String) -> bool:
	var key := id.strip_edges().to_lower()
	match category.strip_edges().to_lower():
		"bgm":
			return discovered_bgm.has(key)
		"sfx":
			return discovered_sfx.has(key)
		"jingles", "jingle":
			return discovered_jingles.has(key)
		"cries", "cry":
			return discovered_cries.has(key)
		_:
			return false


func get_active_bgm_deck() -> AudioStreamPlayer:
	return _bgm_deck_a if _active_deck_is_a else _bgm_deck_b


func get_standby_bgm_deck() -> AudioStreamPlayer:
	return _bgm_deck_b if _active_deck_is_a else _bgm_deck_a


func get_playing_bgm_deck_count() -> int:
	var count: int = 0
	for d in [_bgm_deck_a, _bgm_deck_b]:
		if is_instance_valid(d) and d.playing and not d.stream_paused and d.volume_db > MUTE_DB + 1.0:
			count += 1
	return count


func stop_jingle() -> void:
	if is_instance_valid(_jingle_player) and _jingle_player.playing:
		_jingle_player.stop()
	if is_jingle_playing or is_bgm_ducked or _bgm_paused_for_jingle:
		_on_jingle_finished()


func get_track_bookmark(track_id: String) -> float:
	var key := track_id.strip_edges().to_lower()
	return maxf(0.0, float(_track_bookmarks.get(key, 0.0)))


# ==============================================================================
# 1. Dual-Deck Smooth Zone Crossfade & Overworld Bookmarks
# ==============================================================================

func play_bgm(track_id: String, fade_duration: float = 0.85, resume_position: bool = false) -> void:
	var key := track_id.strip_edges().to_lower()
	if key.is_empty():
		return

	var active_deck: AudioStreamPlayer = get_active_bgm_deck()
	if key == current_track_id and active_deck != null and active_deck.playing:
		return

	if not current_track_id.is_empty() and active_deck != null and active_deck.playing:
		_track_bookmarks[current_track_id] = active_deck.get_playback_position()

	var stream: AudioStream = _resolve_bgm_stream(key)
	if stream == null:
		return

	var standby_deck: AudioStreamPlayer = get_standby_bgm_deck()
	var old_deck: AudioStreamPlayer = active_deck
	var target_db: float = DUCKED_BGM_DB if is_bgm_ducked else NORMAL_BGM_DB

	standby_deck.stream = stream
	standby_deck.pitch_scale = 1.0
	standby_deck.stream_paused = _bgm_paused_for_jingle
	standby_deck.volume_db = MUTE_DB if fade_duration > 0.01 else target_db

	var start_pos: float = 0.0
	if resume_position and _track_bookmarks.has(key):
		start_pos = maxf(0.0, float(_track_bookmarks[key]))
	standby_deck.play(start_pos)
	if _bgm_paused_for_jingle:
		standby_deck.stream_paused = true

	_active_deck_is_a = not _active_deck_is_a
	current_track_id = key

	if key != "battle_final_creature" and key != "bgm_warden_final" and current_intensity_mode != "normal":
		_stop_intensity_layer_immediate()

	if is_instance_valid(_crossfade_tween):
		_crossfade_tween.kill()

	var dur: float = maxf(0.0, fade_duration)
	if dur <= 0.01 or not is_inside_tree():
		standby_deck.volume_db = target_db
		if old_deck != null and old_deck != standby_deck:
			old_deck.stop()
			old_deck.stream_paused = false
			old_deck.volume_db = MUTE_DB
	else:
		_crossfade_tween = create_tween()
		_crossfade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_crossfade_tween.set_parallel(true)
		_crossfade_tween.tween_property(standby_deck, "volume_db", target_db, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if old_deck != null and old_deck != standby_deck and old_deck.playing:
			_crossfade_tween.tween_property(old_deck, "volume_db", MUTE_DB, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		var outgoing_ref: WeakRef = weakref(old_deck)
		_crossfade_tween.chain().tween_callback(func() -> void:
			var node: Variant = outgoing_ref.get_ref()
			if node is AudioStreamPlayer and is_instance_valid(node):
				var pl := node as AudioStreamPlayer
				if pl != get_active_bgm_deck():
					pl.stop()
					pl.stream_paused = false
					pl.volume_db = MUTE_DB
		)

	bgm_changed.emit(current_track_id)


func _is_battle_bgm_id(track_id: String) -> bool:
	var key := track_id.strip_edges().to_lower()
	return key.begins_with("battle_") or key == "bgm_warden_final" or key == "bgm_champion_vex"


func bookmark_overworld_bgm() -> String:
	var active_deck := get_active_bgm_deck()
	if not current_track_id.is_empty() and not _is_battle_bgm_id(current_track_id):
		_bookmarked_overworld_track_id = current_track_id
		if active_deck != null and active_deck.playing:
			_track_bookmarks[current_track_id] = active_deck.get_playback_position()
	return _bookmarked_overworld_track_id


func resume_overworld_bgm(fallback_track_id: String = "basalt_haven", fade_duration: float = 0.85) -> void:
	set_low_hp_alert(false)
	set_battle_intensity("normal")
	var target := _bookmarked_overworld_track_id if not _bookmarked_overworld_track_id.is_empty() else fallback_track_id
	play_bgm(target, fade_duration, true)


func fade_out_bgm(duration: float = 0.6) -> void:
	set_low_hp_alert(false)
	var active_deck := get_active_bgm_deck()
	if not current_track_id.is_empty() and active_deck != null and active_deck.playing:
		_track_bookmarks[current_track_id] = active_deck.get_playback_position()

	if is_instance_valid(_crossfade_tween):
		_crossfade_tween.kill()
	if is_instance_valid(_intensity_tween):
		_intensity_tween.kill()

	var dur := maxf(0.0, duration)
	if dur <= 0.01 or not is_inside_tree():
		_stop_all_bgm_immediate()
		bgm_faded_out.emit()
		return

	_crossfade_tween = create_tween()
	_crossfade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_crossfade_tween.set_parallel(true)
	for deck in [_bgm_deck_a, _bgm_deck_b, _bgm_intensity_layer]:
		if deck != null and deck.playing:
			_crossfade_tween.tween_property(deck, "volume_db", MUTE_DB, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_crossfade_tween.chain().tween_callback(func() -> void:
		_stop_all_bgm_immediate()
		bgm_faded_out.emit()
	)


func _stop_all_bgm_immediate() -> void:
	for deck in [_bgm_deck_a, _bgm_deck_b, _bgm_intensity_layer]:
		if deck != null:
			deck.stop()
			deck.stream_paused = false
			deck.volume_db = MUTE_DB
			deck.pitch_scale = 1.0
	current_track_id = ""
	_bgm_paused_for_jingle = false
	if current_intensity_mode != "normal":
		current_intensity_mode = "normal"
		battle_intensity_changed.emit("normal")


func _stop_intensity_layer_immediate() -> void:
	if is_instance_valid(_intensity_tween):
		_intensity_tween.kill()
	if _bgm_intensity_layer != null:
		_bgm_intensity_layer.stop()
		_bgm_intensity_layer.volume_db = MUTE_DB
	var active_deck := get_active_bgm_deck()
	if active_deck != null:
		active_deck.pitch_scale = 1.0
	current_intensity_mode = "normal"
	battle_intensity_changed.emit("normal")


# ==============================================================================
# 2. BW2-Style Final-Creature Intensity Shift
# ==============================================================================

func set_battle_intensity(mode: String) -> void:
	var clean_mode := "final_creature" if mode.strip_edges().to_lower() == "final_creature" else "normal"
	if clean_mode == current_intensity_mode:
		return

	current_intensity_mode = clean_mode
	var active_deck := get_active_bgm_deck()

	if is_instance_valid(_intensity_tween):
		_intensity_tween.kill()

	if clean_mode == "normal":
		if is_inside_tree():
			_intensity_tween = create_tween()
			_intensity_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_intensity_tween.set_parallel(true)
			if active_deck != null:
				_intensity_tween.tween_property(active_deck, "pitch_scale", 1.0, 0.30)
			if _bgm_intensity_layer != null and _bgm_intensity_layer.playing:
				_intensity_tween.tween_property(_bgm_intensity_layer, "volume_db", MUTE_DB, 0.35)
				_intensity_tween.chain().tween_callback(func() -> void:
					if current_intensity_mode == "normal" and _bgm_intensity_layer != null:
						_bgm_intensity_layer.stop()
				)
		else:
			if active_deck != null:
				active_deck.pitch_scale = 1.0
			if _bgm_intensity_layer != null:
				_bgm_intensity_layer.stop()
				_bgm_intensity_layer.volume_db = MUTE_DB
		battle_intensity_changed.emit("normal")
		return

	# "final_creature": BW2 "Victory Is Right Before Your Eyes!" surge
	play_sfx("intensity_stinger", 0.02, -2.0)

	# Priority 1: Auto-discovered bgm_warden_final or battle_final_creature on disk
	if discovered_bgm.has("bgm_warden_final"):
		play_bgm("bgm_warden_final", 0.45, false)
		current_intensity_mode = "final_creature"
		battle_intensity_changed.emit("final_creature")
		return
	if discovered_bgm.has("battle_final_creature"):
		play_bgm("battle_final_creature", 0.45, false)
		current_intensity_mode = "final_creature"
		battle_intensity_changed.emit("final_creature")
		return

	# Priority 2: Dedicated synchronized stem file if present on disk
	var stem_path := str(bgm_intensity_paths.get(current_track_id, ""))
	if not stem_path.is_empty():
		var stem_stream := _load_external_stream(stem_path)
		if stem_stream != null:
			_start_intensity_layer(stem_stream, active_deck.get_playback_position() if active_deck != null else 0.0, 1.0)
			battle_intensity_changed.emit("final_creature")
			return

	# Priority 3: Procedural pitch_scale 1.06 boost + synchronized energetic layer
	var fallback_layer := _get_or_build_procedural_bgm("battle_final_creature_layer")
	_start_intensity_layer(
		fallback_layer,
		active_deck.get_playback_position() if (active_deck != null and active_deck.playing) else 0.0,
		FINAL_CREATURE_PITCH_FALLBACK
	)
	if active_deck != null:
		if is_inside_tree():
			var p_tw := create_tween()
			p_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			p_tw.tween_property(active_deck, "pitch_scale", FINAL_CREATURE_PITCH_FALLBACK, 0.35).set_trans(Tween.TRANS_SINE)
		else:
			active_deck.pitch_scale = FINAL_CREATURE_PITCH_FALLBACK

	battle_intensity_changed.emit("final_creature")


func _start_intensity_layer(stream: AudioStream, sync_pos: float, pitch: float) -> void:
	if _bgm_intensity_layer == null or stream == null:
		return
	_bgm_intensity_layer.stream = stream
	_bgm_intensity_layer.pitch_scale = pitch
	_bgm_intensity_layer.volume_db = MUTE_DB
	_bgm_intensity_layer.play(maxf(0.0, sync_pos))

	if is_inside_tree():
		_intensity_tween = create_tween()
		_intensity_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_intensity_tween.tween_property(_bgm_intensity_layer, "volume_db", INTENSITY_LAYER_DB, 0.45).set_trans(Tween.TRANS_SINE)
	else:
		_bgm_intensity_layer.volume_db = INTENSITY_LAYER_DB


# ==============================================================================
# 3. Low-HP Alert Pulse, Pooled Classic SFX & Species Cries
# ==============================================================================

func set_low_hp_alert(active: bool) -> void:
	if low_hp_alert_active == active:
		return
	low_hp_alert_active = active
	_low_hp_timer = 0.05 if active else 0.0
	low_hp_alert_changed.emit(low_hp_alert_active)


func _process(delta: float) -> void:
	if is_jingle_playing and (not is_instance_valid(_jingle_player) or not _jingle_player.playing):
		_on_jingle_finished()
	if not low_hp_alert_active:
		return
	_low_hp_timer -= delta
	if _low_hp_timer <= 0.0:
		_low_hp_timer = LOW_HP_PULSE_INTERVAL_SEC
		var cue_id := "low_hp_beep" if discovered_sfx.has("low_hp_beep") else "low_hp_pulse"
		play_sfx(cue_id, 0.0, -10.0)


func play_sfx(sfx_id: String, pitch_variance: float = 0.05, volume_db: float = 0.0) -> AudioStreamPlayer:
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	var key := sfx_id.strip_edges().to_lower()
	var stream := _resolve_sfx_stream(key)
	if stream == null:
		return null

	var player := _acquire_sfx_player()
	var pv := maxf(0.0, pitch_variance)
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(1.0 + randf_range(-pv, pv), 0.5, 2.0)
	player.play()
	return player


func play_cry(creature_dict_or_id: Variant, pitch_override: float = 1.0) -> AudioStreamPlayer:
	if _sfx_pool.is_empty():
		_setup_sfx_pool()

	# 1. Creature Dictionary payload: auto-detect Triple Fusion vs 2-Part Fusion vs Base Species
	if creature_dict_or_id is Dictionary:
		var mon := creature_dict_or_id as Dictionary
		if bool(mon.get("is_triple_fused", false)):
			var raw_tri: Variant = mon.get("triple_species_ids", [])
			if raw_tri is Array and (raw_tri as Array).size() >= 3:
				return play_triple_fusion_cry(raw_tri as Array, pitch_override)
		if bool(mon.get("is_fused", false)):
			var h_id := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
			var b_id := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
			if not h_id.is_empty() and not b_id.is_empty():
				return play_fusion_cry(h_id, b_id, pitch_override)
		var base_sp := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
		return _play_base_cry(base_sp, pitch_override)

	# 2. String ID: supports base ("pikachu"), 2-part ("charizard.blastoise"), or 3-part ("articuno.zapdos.moltres")
	var raw_str := str(creature_dict_or_id).strip_edges().to_lower()
	if raw_str.contains("."):
		var parts := raw_str.split(".", false)
		if parts.size() >= 3:
			return play_triple_fusion_cry([parts[0], parts[1], parts[2]], pitch_override)
		if parts.size() == 2:
			return play_fusion_cry(parts[0], parts[1], pitch_override)

	return _play_base_cry(raw_str, pitch_override)


func _play_base_cry(species_id: String, pitch_override: float = 1.0) -> AudioStreamPlayer:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		key = "kindlony"
	var stream := _resolve_cry_stream(key)
	if stream == null:
		return null

	var p_val := clampf(pitch_override, 0.5, 2.0)
	var player := _acquire_sfx_player()
	player.stream = stream
	player.volume_db = -1.0
	player.pitch_scale = p_val
	player.play()

	var sp_arr: Array[String] = [key]
	last_cry_info = {
		"mode": "base",
		"species": sp_arr,
		"external": discovered_cries.has(key),
		"layers": [{ "species_id": key, "delay": 0.0, "pitch": p_val, "volume_db": -1.0 }],
	}
	cry_played.emit("base", sp_arr)
	return player


func play_fusion_cry(head_id: String, body_id: String, pitch_override: float = 1.0) -> AudioStreamPlayer:
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	var h_key := head_id.strip_edges().to_lower()
	var b_key := body_id.strip_edges().to_lower()
	if h_key.is_empty():
		h_key = "kindlony"
	if b_key.is_empty():
		return _play_base_cry(h_key, pitch_override)

	var h_pitch := clampf(FUSION_HEAD_PITCH * pitch_override, 0.5, 2.0)
	var b_pitch := clampf(FUSION_BODY_PITCH * pitch_override, 0.5, 2.0)
	var h_db := -1.0
	var b_db := -1.5

	var lead_player := _play_cry_voice(h_key, h_pitch, h_db)
	_schedule_cry_voice(b_key, b_pitch, b_db, FUSION_BODY_DELAY_SEC)

	var sp_arr: Array[String] = [h_key, b_key]
	last_cry_info = {
		"mode": "fusion_2",
		"species": sp_arr,
		"layers": [
			{ "species_id": h_key, "delay": 0.0, "pitch": h_pitch, "volume_db": h_db },
			{ "species_id": b_key, "delay": FUSION_BODY_DELAY_SEC, "pitch": b_pitch, "volume_db": b_db },
		],
	}
	cry_played.emit("fusion_2", sp_arr)
	return lead_player


func play_triple_fusion_cry(species_ids: Array, pitch_override: float = 1.0) -> AudioStreamPlayer:
	if _sfx_pool.is_empty():
		_setup_sfx_pool()
	var clean_ids: Array[String] = []
	for raw_id in species_ids:
		var sid := str(raw_id).strip_edges().to_lower()
		if not sid.is_empty():
			clean_ids.append(sid)
		if clean_ids.size() >= 3:
			break
	if clean_ids.is_empty():
		return _play_base_cry("kindlony", pitch_override)
	if clean_ids.size() == 1:
		return _play_base_cry(clean_ids[0], pitch_override)
	if clean_ids.size() == 2:
		return play_fusion_cry(clean_ids[0], clean_ids[1], pitch_override)

	var apex_db: float = -1.0 + TRIPLE_APEX_DB_BOOST # +1.5 dB Apex presence
	var lead_player: AudioStreamPlayer = null
	var layers_info: Array[Dictionary] = []

	for i in range(3):
		var sid := clean_ids[i]
		var delay_s: float = TRIPLE_CHORUS_DELAYS[i]
		var p_val: float = clampf(TRIPLE_CHORUS_PITCHES[i] * pitch_override, 0.5, 2.0)
		layers_info.append({ "species_id": sid, "delay": delay_s, "pitch": p_val, "volume_db": apex_db })
		if delay_s <= 0.001:
			lead_player = _play_cry_voice(sid, p_val, apex_db)
		else:
			_schedule_cry_voice(sid, p_val, apex_db, delay_s)

	last_cry_info = {
		"mode": "fusion_3",
		"species": clean_ids,
		"apex_db_boost": TRIPLE_APEX_DB_BOOST,
		"layers": layers_info,
	}
	cry_played.emit("fusion_3", clean_ids)
	return lead_player


func _play_cry_voice(species_id: String, pitch_val: float, vol_db: float) -> AudioStreamPlayer:
	var stream := _resolve_cry_stream(species_id)
	if stream == null:
		return null
	var player := _acquire_sfx_player()
	player.stream = stream
	player.volume_db = vol_db
	player.pitch_scale = clampf(pitch_val, 0.5, 2.0)
	player.play()
	return player


func _schedule_cry_voice(species_id: String, pitch_val: float, vol_db: float, delay_sec: float) -> void:
	if delay_sec <= 0.001 or not is_inside_tree() or get_tree() == null:
		_play_cry_voice(species_id, pitch_val, vol_db)
		return
	var timer := get_tree().create_timer(delay_sec, true, false, true)
	timer.timeout.connect(func() -> void:
		if is_inside_tree():
			_play_cry_voice(species_id, pitch_val, vol_db)
	, CONNECT_ONE_SHOT)


func _acquire_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_pool:
		if not p.playing:
			return p
	var chosen := _sfx_pool[_sfx_cursor % _sfx_pool.size()]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	return chosen


# ==============================================================================
# 4. BGM Ducking for Classic Jingles (play_jingle)
# ==============================================================================

func play_jingle(jingle_id: String) -> AudioStreamPlayer:
	var key := jingle_id.strip_edges().to_lower()
	if key.is_empty():
		return null
	if key == "item_found" and not discovered_jingles.has("item_found"):
		key = "item_get"
	if _jingle_player == null:
		_setup_jingle_player()

	var stream := _resolve_jingle_stream(key)
	if stream == null:
		return null

	var should_pause_bgm: bool = PAUSE_BGM_JINGLES.has(key)
	active_jingle_id = key
	is_jingle_playing = true
	_duck_bgm_for_jingle(should_pause_bgm)

	_jingle_player.stop()
	_jingle_player.stream = stream
	_jingle_player.volume_db = 0.0
	_jingle_player.pitch_scale = 1.0
	_jingle_player.play()

	jingle_started.emit(key)
	return _jingle_player


func _duck_bgm_for_jingle(pause_bgm: bool) -> void:
	is_bgm_ducked = true
	if is_instance_valid(_duck_tween):
		_duck_tween.kill()

	var active_deck := get_active_bgm_deck()
	if pause_bgm:
		_bgm_paused_for_jingle = true
		if active_deck != null and active_deck.playing:
			active_deck.volume_db = DUCKED_BGM_DB
			active_deck.stream_paused = true
		if _bgm_intensity_layer != null and _bgm_intensity_layer.playing:
			_bgm_intensity_layer.stream_paused = true
		return

	_bgm_paused_for_jingle = false
	if active_deck != null:
		active_deck.stream_paused = false
	if _bgm_intensity_layer != null:
		_bgm_intensity_layer.stream_paused = false
	if is_inside_tree() and active_deck != null and active_deck.playing:
		_duck_tween = create_tween()
		_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_duck_tween.tween_property(active_deck, "volume_db", DUCKED_BGM_DB, 0.14).set_trans(Tween.TRANS_SINE)
	elif active_deck != null:
		active_deck.volume_db = DUCKED_BGM_DB


func _on_jingle_finished() -> void:
	var finished_id := active_jingle_id
	is_jingle_playing = false
	active_jingle_id = ""
	_restore_bgm_after_jingle()
	if not finished_id.is_empty():
		jingle_finished.emit(finished_id)


func _restore_bgm_after_jingle() -> void:
	is_bgm_ducked = false
	var was_paused := _bgm_paused_for_jingle
	_bgm_paused_for_jingle = false

	if is_instance_valid(_duck_tween):
		_duck_tween.kill()

	var active_deck := get_active_bgm_deck()
	if was_paused:
		if active_deck != null:
			active_deck.stream_paused = false
		if _bgm_intensity_layer != null:
			_bgm_intensity_layer.stream_paused = false

	if active_deck != null and active_deck.playing:
		if is_inside_tree():
			_duck_tween = create_tween()
			_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_duck_tween.tween_property(active_deck, "volume_db", NORMAL_BGM_DB, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			active_deck.volume_db = NORMAL_BGM_DB


func get_zone_bgm_id(zone_or_scene_path: String) -> String:
	var key := zone_or_scene_path.strip_edges().to_lower()
	if key.contains("valencius_lab"):
		return "valencius_lab"
	if key.contains("amber_preserve"):
		return "amber_preserve"
	if key.contains("arcade"):
		return "bgm_amber_arcade"
	if key.contains("hidden_grotto"):
		return "hidden_grotto"
	if key.contains("epoch_citadel") or key.contains("council") or key.contains("observatory"):
		return "epoch_citadel"
	if key.contains("sparkcrag"):
		return "sparkcrag_city"
	if key.contains("caldera"):
		return "caldera_flats"
	if key.contains("fernwood") or key.contains("canopy"):
		return "fernwood_canopy"
	if key.contains("storm_glass") or key.contains("spire"):
		return "storm_glass_lattice"
	if key.contains("title"):
		return "title"
	return "basalt_haven"


# ==============================================================================
# Priority Stream Resolution (Custom File -> Export Registry -> Procedural WAV)
# ==============================================================================

func _load_external_stream(res_path: String) -> AudioStream:
	if res_path.is_empty():
		return null
	if _loaded_stream_cache.has(res_path):
		return _loaded_stream_cache[res_path] as AudioStream

	# 1. Standard Godot ResourceLoader (handles imported .ogg/.wav/.mp3 in editor & exported PCK)
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is AudioStream:
			_loaded_stream_cache[res_path] = res
			return res as AudioStream

	# 2. Direct runtime drop-in loader (lets users drop unimported .wav/.ogg/.mp3 straight into assets/audio/)
	if FileAccess.file_exists(res_path):
		var ext := res_path.get_extension().to_lower()
		var direct: AudioStream = null
		if ext == "ogg":
			direct = AudioStreamOggVorbis.load_from_file(res_path)
		elif ext == "mp3":
			direct = AudioStreamMP3.load_from_file(res_path)
		elif ext == "wav":
			direct = AudioStreamWAV.load_from_file(res_path)
		if direct != null:
			_loaded_stream_cache[res_path] = direct
			return direct

	return null


func _resolve_bgm_stream(track_id: String) -> AudioStream:
	# Priority 1: Auto-discovered file in res://assets/audio/bgm/
	if discovered_bgm.has(track_id):
		var found := _load_external_stream(str(discovered_bgm[track_id]))
		if found != null:
			return found
	# Priority 2: Explicit exported bgm_track_paths override
	var ext_path := str(bgm_track_paths.get(track_id, ""))
	if not ext_path.is_empty():
		var loaded := _load_external_stream(ext_path)
		if loaded != null:
			return loaded
	# Priority 3: Procedural AudioStreamWAV loop fallback
	return _get_or_build_procedural_bgm(track_id)


func _resolve_sfx_stream(sfx_id: String) -> AudioStream:
	if discovered_sfx.has(sfx_id):
		var found := _load_external_stream(str(discovered_sfx[sfx_id]))
		if found != null:
			return found
	var ext_path := str(sfx_paths.get(sfx_id, ""))
	if not ext_path.is_empty():
		var loaded := _load_external_stream(ext_path)
		if loaded != null:
			return loaded
	return _get_or_build_procedural_sfx(sfx_id)


func _resolve_jingle_stream(jingle_id: String) -> AudioStream:
	if discovered_jingles.has(jingle_id):
		var found := _load_external_stream(str(discovered_jingles[jingle_id]))
		if found != null:
			return found
	var ext_path := str(jingle_paths.get(jingle_id, ""))
	if not ext_path.is_empty():
		var loaded := _load_external_stream(ext_path)
		if loaded != null:
			return loaded
	return _get_or_build_procedural_jingle(jingle_id)


func _resolve_cry_stream(species_id: String) -> AudioStream:
	if discovered_cries.has(species_id):
		var found := _load_external_stream(str(discovered_cries[species_id]))
		if found != null:
			return found
	return _get_or_build_procedural_cry(species_id)


# ==============================================================================
# Procedural AudioStreamWAV Synthesizers (BGM, Classic SFX, Jingles, Species Cries)
# ==============================================================================

func _get_or_build_procedural_bgm(track_id: String) -> AudioStreamWAV:
	if _procedural_bgm_cache.has(track_id):
		return _procedural_bgm_cache[track_id] as AudioStreamWAV

	var notes: Array[float] = [261.63, 329.63, 392.00, 329.63]
	var note_dur: float = 0.36
	var amp: float = 0.14
	if track_id == "battle_final_creature_layer" or track_id == "bgm_warden_final" or track_id == "battle_final_creature":
		notes = [523.25, 659.25, 783.99, 1046.50, 783.99, 659.25]
		note_dur = 0.14
		amp = 0.18
	elif track_id == "bgm_champion_vex" or track_id == "battle_champion":
		notes = [293.66, 349.23, 440.00, 523.25, 440.00, 587.33]
		note_dur = 0.16
		amp = 0.17
	elif track_id.begins_with("battle_"):
		notes = [220.00, 261.63, 329.63, 293.66, 329.63, 392.00]
		note_dur = 0.20
		amp = 0.16
	elif track_id == "bgm_amber_arcade":
		notes = [392.00, 493.88, 587.33, 783.99, 659.25, 587.33, 493.88, 587.33]
		note_dur = 0.16
		amp = 0.15
	elif track_id == "hidden_grotto" or track_id == "valencius_lab":
		notes = [293.66, 349.23, 440.00, 523.25]
		note_dur = 0.42
		amp = 0.12

	var wav := _build_wav_sequence(notes, note_dur, amp, true)
	_procedural_bgm_cache[track_id] = wav
	return wav


func _get_or_build_procedural_sfx(sfx_id: String) -> AudioStreamWAV:
	if _procedural_sfx_cache.has(sfx_id):
		return _procedural_sfx_cache[sfx_id] as AudioStreamWAV

	var wav: AudioStreamWAV
	match sfx_id:
		# Classic UI & Overworld cues
		"ui_confirm":
			wav = _build_wav_custom([880.0, 1174.66], [0.032, 0.055], 0.30, false)
		"ui_cancel":
			wav = _build_wav_custom([523.25, 349.23], [0.035, 0.065], 0.28, false)
		"ui_cursor", "ui_select":
			wav = _build_wav_custom([740.0], [0.028], 0.24, false)
		"wall_bump":
			wav = _build_wav_custom([130.81, 98.0], [0.04, 0.05], 0.36, false)
		"door_slide":
			wav = _build_wav_custom([587.33, 880.0, 1174.66], [0.04, 0.045, 0.09], 0.30, false)
		"ledge_hop":
			wav = _build_wav_sweep(260.0, 580.0, 0.14, 0.30)
		"exclamation_alert":
			wav = _build_wav_custom([1046.50, 1567.98], [0.045, 0.13], 0.38, false)
		"pc_boot":
			wav = _build_wav_custom([440.0, 659.25, 880.0, 1318.51], [0.04, 0.04, 0.045, 0.12], 0.32, false)

		# Classic Battle & Capture cues
		"hit_normal", "hit":
			wav = _build_wav_custom([240.0, 146.83], [0.035, 0.075], 0.38, false)
		"hit_super_effective":
			wav = _build_wav_custom([523.25, 392.0, 196.0, 110.0], [0.03, 0.035, 0.045, 0.11], 0.44, false)
		"hit_not_very_effective":
			wav = _build_wav_custom([175.0, 155.0], [0.04, 0.055], 0.26, false)
		"faint_drop":
			wav = _build_wav_sweep(520.0, 110.0, 0.34, 0.36)
		"stat_up":
			wav = _build_wav_sweep(340.0, 960.0, 0.24, 0.32)
		"stat_down":
			wav = _build_wav_sweep(760.0, 220.0, 0.24, 0.32)
		"orb_throw":
			wav = _build_wav_sweep(380.0, 860.0, 0.15, 0.30)
		"orb_bounce":
			wav = _build_wav_custom([310.0, 210.0], [0.035, 0.045], 0.32, false)
		"orb_shake":
			wav = _build_wav_custom([440.0, 523.25, 440.0], [0.035, 0.04, 0.035], 0.28, false)
		"orb_click":
			wav = _build_wav_custom([987.77, 1318.51, 1567.98], [0.03, 0.04, 0.12], 0.36, false)
		"low_hp_beep":
			wav = _build_wav_custom([783.99, 0.0, 587.33], [0.055, 0.045, 0.065], 0.24, false)

		# Paleo-Tech & Conduit cues
		"low_hp_pulse":
			wav = _build_wav_custom([440.0, 0.0, 392.0], [0.065, 0.055, 0.095], 0.24, false)
		"intensity_stinger":
			wav = _build_wav_custom([440.0, 554.37, 659.25, 880.0], [0.055, 0.055, 0.06, 0.18], 0.36, false)
		"conduit_recall":
			wav = _build_wav_custom([880.0, 659.25, 440.0, 293.66], [0.07, 0.07, 0.09, 0.18], 0.34, false)
		"conduit_arrive":
			wav = _build_wav_custom([392.0, 587.33, 783.99, 1174.66], [0.05, 0.06, 0.07, 0.18], 0.34, false)
		"blackout_alarm":
			wav = _build_wav_custom([349.23, 277.18, 220.0], [0.09, 0.09, 0.22], 0.32, false)
		"sonic_ring":
			wav = _build_wav_custom([783.99, 1046.50, 1318.51], [0.04, 0.05, 0.11], 0.32, false)
		"parry":
			wav = _build_wav_custom([783.99, 1046.50], [0.045, 0.12], 0.34, false)
		"glitch":
			wav = _build_wav_custom([210.0, 920.0, 310.0], [0.025, 0.025, 0.045], 0.30, false)
		"heal":
			wav = _build_wav_custom([493.88, 493.88, 493.88, 415.30, 659.25], [0.09, 0.09, 0.09, 0.11, 0.22], 0.32, false)
		"orb_pop":
			wav = _build_wav_custom([987.77, 1318.51, 1567.98], [0.04, 0.05, 0.12], 0.34, false)
		_:
			wav = _build_wav_custom([659.25, 880.0], [0.04, 0.07], 0.28, false)

	_procedural_sfx_cache[sfx_id] = wav
	return wav


func _get_or_build_procedural_jingle(jingle_id: String) -> AudioStreamWAV:
	if _procedural_jingle_cache.has(jingle_id):
		return _procedural_jingle_cache[jingle_id] as AudioStreamWAV

	var wav: AudioStreamWAV
	match jingle_id:
		"heal_jingle":
			# Classic 5-note Med-Bay recovery cadence
			wav = _build_wav_custom([493.88, 493.88, 493.88, 415.30, 659.25], [0.11, 0.11, 0.11, 0.12, 0.32], 0.34, false)
		"level_up":
			wav = _build_wav_custom([523.25, 587.33, 659.25, 783.99, 1046.50], [0.07, 0.07, 0.07, 0.09, 0.26], 0.34, false)
		"item_get", "item_found":
			wav = _build_wav_custom([587.33, 739.99, 880.0, 1174.66], [0.07, 0.07, 0.08, 0.24], 0.34, false)
		"badge_get":
			# Heroic Apex Trial Emblem fanfare
			wav = _build_wav_custom([523.25, 659.25, 783.99, 1046.50, 987.77, 1046.50, 1318.51], [0.09, 0.09, 0.09, 0.14, 0.08, 0.10, 0.34], 0.36, false)
		"catch_success":
			wav = _build_wav_custom([523.25, 659.25, 783.99, 659.25, 1046.50], [0.08, 0.08, 0.08, 0.09, 0.30], 0.35, false)
		"evolution_complete":
			wav = _build_wav_custom([440.0, 554.37, 659.25, 880.0, 1108.73, 1318.51], [0.08, 0.08, 0.08, 0.10, 0.10, 0.34], 0.36, false)
		_:
			wav = _build_wav_custom([523.25, 659.25, 783.99, 1046.50], [0.08, 0.08, 0.09, 0.24], 0.32, false)

	_procedural_jingle_cache[jingle_id] = wav
	return wav


func _get_or_build_procedural_cry(species_id: String) -> AudioStreamWAV:
	if _procedural_cry_cache.has(species_id):
		return _procedural_cry_cache[species_id] as AudioStreamWAV

	# Deterministic pitch-swept procedural cry unique to each species_id
	var h: int = abs(species_id.hash())
	var base_hz: float = 240.0 + float(h % 340)
	var mid_hz: float = base_hz * (1.25 + float((h >> 4) % 45) / 100.0)
	var end_hz: float = base_hz * (0.72 + float((h >> 8) % 55) / 100.0)
	var vibrato_hz: float = 16.0 + float((h >> 12) % 24)
	var dur: float = 0.26 + float((h >> 16) % 14) / 100.0

	var sample_rate: int = 16000
	var total_samples: int = maxi(1, int(float(sample_rate) * dur))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sample_rate
	var bytes := PackedByteArray()
	bytes.resize(total_samples)

	var phase: float = 0.0
	for s in range(total_samples):
		var prog: float = float(s) / float(total_samples)
		var f: float = lerpf(base_hz, mid_hz, prog * 2.0) if prog < 0.5 else lerpf(mid_hz, end_hz, (prog - 0.5) * 2.0)
		f *= 1.0 + sin(TAU * vibrato_hz * (float(s) / float(sample_rate))) * 0.05
		phase += TAU * f / float(sample_rate)
		var env: float = minf(1.0, prog * 12.0) * clampf(1.0 - maxf(0.0, (prog - 0.65) / 0.35), 0.0, 1.0)
		# Crisp retro FM/harmonic prehistoric timbre
		var val: float = (sin(phase) * 0.65 + sin(phase * 2.0) * 0.25 + sin(phase * 3.0) * 0.10) * 0.38 * env
		bytes[s] = int(clampf(val * 127.0, -127.0, 127.0)) & 0xFF

	wav.data = bytes
	_procedural_cry_cache[species_id] = wav
	return wav


func _build_wav_sweep(start_hz: float, end_hz: float, duration_sec: float, amp: float) -> AudioStreamWAV:
	var sample_rate: int = 16000
	var total_samples: int = maxi(1, int(float(sample_rate) * maxf(0.03, duration_sec)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sample_rate
	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var phase: float = 0.0
	for s in range(total_samples):
		var prog: float = float(s) / float(total_samples)
		var f: float = lerpf(start_hz, end_hz, prog)
		phase += TAU * f / float(sample_rate)
		var env: float = clampf(1.0 - prog, 0.0, 1.0)
		var val: float = sin(phase) * amp * env
		bytes[s] = int(clampf(val * 127.0, -127.0, 127.0)) & 0xFF
	wav.data = bytes
	return wav


func _build_wav_sequence(notes_hz: Array[float], note_dur: float, amp: float, loop_wav: bool) -> AudioStreamWAV:
	var durs: Array[float] = []
	for _n in notes_hz:
		durs.append(note_dur)
	return _build_wav_custom(notes_hz, durs, amp, loop_wav)


func _build_wav_custom(notes_hz: Array[float], durations: Array[float], amp: float, loop_wav: bool) -> AudioStreamWAV:
	var sample_rate: int = 16000
	var total_sec: float = 0.0
	for i in range(notes_hz.size()):
		total_sec += durations[i] if i < durations.size() else 0.10
	var total_samples: int = maxi(1, int(float(sample_rate) * total_sec))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sample_rate
	if loop_wav:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = total_samples

	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var cursor: int = 0
	for i in range(notes_hz.size()):
		var freq: float = notes_hz[i]
		var dur: float = durations[i] if i < durations.size() else 0.10
		var count: int = mini(total_samples - cursor, int(float(sample_rate) * dur))
		for s in range(count):
			if freq <= 1.0:
				bytes[cursor + s] = 0
			else:
				var t: float = float(s) / float(sample_rate)
				var env: float = 1.0 if loop_wav else clampf(1.0 - (float(s) / maxf(1.0, float(count))), 0.0, 1.0)
				var val: float = sin(TAU * freq * t) * amp * env
				bytes[cursor + s] = int(clampf(val * 127.0, -127.0, 127.0)) & 0xFF
		cursor += count

	wav.data = bytes
	return wav
