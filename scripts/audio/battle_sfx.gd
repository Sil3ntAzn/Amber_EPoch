class_name BattleSFX
extends Node

## Procedural SFX manager supporting both static convenience cues and grouped
## scene instances ("battle_sfx") with BattleSFX.Cue enum playback.

enum Cue {
	PARRY,
	HEAL,
	LEVEL_UP,
	EVOLVE,
	BUY,
	CONFIRM,
	CANCEL,
}


func _ready() -> void:
	if not is_in_group("battle_sfx"):
		add_to_group("battle_sfx")


func play(cue: Cue, delay: float = 0.0, pitch_scale: float = 1.0) -> void:
	if delay > 0.0 and is_inside_tree() and get_tree() != null:
		get_tree().create_timer(delay).timeout.connect(_play_enum_cue.bind(cue, pitch_scale), CONNECT_ONE_SHOT)
	else:
		_play_enum_cue(cue, pitch_scale)


func _play_enum_cue(cue: Cue, pitch_scale: float) -> void:
	match cue:
		Cue.PARRY:
			_play_notes(self, [783.99, 1046.50], [0.05, 0.14], pitch_scale)
		Cue.HEAL:
			_play_notes(self, [493.88, 493.88, 493.88, 415.30, 659.25], [0.11, 0.11, 0.11, 0.13, 0.28], pitch_scale)
		Cue.LEVEL_UP:
			_play_notes(self, [523.25, 659.25, 783.99, 1046.50], [0.08, 0.08, 0.08, 0.22], pitch_scale)
		Cue.EVOLVE:
			_play_notes(self, [440.0, 554.37, 659.25, 880.0], [0.10, 0.10, 0.12, 0.30], pitch_scale)
		Cue.BUY:
			_play_notes(self, [987.77, 1318.51], [0.07, 0.16], pitch_scale)
		Cue.CANCEL:
			_play_notes(self, [440.0, 330.0], [0.05, 0.08], pitch_scale)
		_:
			_play_notes(self, [660.0, 880.0], [0.05, 0.08], pitch_scale)


static func play_heal_chime(host: Node) -> void:
	_play_notes(host, [493.88, 493.88, 493.88, 415.30, 659.25], [0.11, 0.11, 0.11, 0.13, 0.28], 1.0)


static func play_cue(cue_name: String, host: Node) -> void:
	match cue_name.to_lower():
		"heal", "heal_chime":
			play_heal_chime(host)
		"parry":
			_play_notes(host, [783.99, 1046.50], [0.05, 0.14], 1.15)
		"level_up":
			_play_notes(host, [523.25, 659.25, 783.99, 1046.50], [0.08, 0.08, 0.08, 0.22], 1.0)
		"evolve", "evolution":
			_play_notes(host, [440.0, 554.37, 659.25, 880.0], [0.10, 0.10, 0.12, 0.30], 1.0)
		"buy", "coin", "amulet_coin":
			_play_notes(host, [987.77, 1318.51], [0.07, 0.16], 1.0)
		"confirm", "ui_confirm":
			_play_notes(host, [660.0, 880.0], [0.05, 0.08], 1.0)
		"select", "ui_select", "ui_cursor":
			_play_notes(host, [740.0], [0.032], 1.0)
		"focus", "ui_focus":
			_play_notes(host, [620.0], [0.024], 1.0)
		"hit", "hit_normal":
			_play_notes(host, [240.0, 146.83], [0.035, 0.075], 1.0)
		"door_slide", "door_enter":
			_play_notes(host, [587.33, 880.0, 1174.66], [0.05, 0.05, 0.11], 1.0)
		"door_exit":
			_play_notes(host, [1046.50, 783.99, 587.33], [0.05, 0.06, 0.11], 1.0)
		"orb_toss":
			_play_notes(host, [392.0, 523.25, 659.25], [0.04, 0.05, 0.06], 1.1)
		"orb_pop":
			_play_notes(host, [987.77, 1318.51, 1567.98], [0.04, 0.05, 0.12], 1.0)
		"creature_cry":
			_play_notes(host, [622.25, 783.99, 523.25, 880.0], [0.05, 0.06, 0.05, 0.14], 1.05)
		"glitch":
			_play_notes(host, [220.0, 932.33, 311.13], [0.03, 0.03, 0.05], 1.0)
		"cancel", "ui_cancel":
			_play_notes(host, [440.0, 330.0], [0.05, 0.08], 1.0)
		_:
			_play_notes(host, [660.0], [0.08], 1.0)


static func play_text_blip(host: Node, pitch_scale: float = 1.0) -> void:
	_play_notes(host, [560.0], [0.022], clampf(pitch_scale, 0.75, 1.45))


static func _play_notes(host: Node, notes_hz: Array, durations: Array, pitch_scale: float = 1.0) -> void:
	if host == null or not host.is_inside_tree():
		return
	var sample_rate: int = 22050
	var total_sec: float = 0.0
	for i in range(notes_hz.size()):
		total_sec += float(durations[i]) if i < durations.size() else 0.10
	var total_samples: int = int(float(sample_rate) * total_sec)
	if total_samples <= 0:
		return

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = sample_rate
	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var cursor: int = 0
	for i in range(notes_hz.size()):
		var freq: float = float(notes_hz[i]) * maxf(0.25, pitch_scale)
		var dur: float = float(durations[i]) if i < durations.size() else 0.10
		var count: int = mini(total_samples - cursor, int(float(sample_rate) * dur))
		for s in range(count):
			var t: float = float(s) / float(sample_rate)
			var env: float = clampf(1.0 - (float(s) / maxf(1.0, float(count))), 0.0, 1.0)
			var val: float = sin(TAU * freq * t) * 0.45 * env
			bytes[cursor + s] = int(clampf(val * 127.0, -127.0, 127.0)) & 0xFF
		cursor += count
	wav.data = bytes

	var player := AudioStreamPlayer.new()
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("SFX") >= 0:
		player.bus = &"SFX"
	player.stream = wav
	player.finished.connect(player.queue_free)
	player.tree_exiting.connect(func() -> void:
		player.stop()
		player.stream = null
	)
	host.add_child(player)
	player.play()
