extends Node

## Global TrainerSettings Autoload Singleton (user://trainer_settings.cfg).
## Completely decoupled from per-slot save files (user://save_slot_0.json) so starting
## a NEW GAME never resets the player's audio levels, text speed, gameplay toggles,
## or custom InputMap key/gamepad bindings.
## Auto-loads on boot in _ready() before CinematicIntro / TitleScreen initialize.

signal settings_loaded
signal settings_saved(path: String)
signal settings_changed
signal battle_style_changed(new_style: String)
signal game_speed_changed(multiplier: float)
signal controls_changed(action_name: String)
signal input_device_changed(device: String)

const SETTINGS_PATH: String = "user://settings.cfg"
const LEGACY_SETTINGS_PATH: String = "user://trainer_settings.cfg"
const VALID_TEXT_SPEEDS: Array[String] = ["slow", "normal", "fast", "instant"]
const DIALOGUE_ADVANCE_DEBOUNCE_SEC: float = 0.12
const DIALOGUE_FAST_FORWARD_MULT: float = 2.5
const VALID_WINDOW_MODES: Array[String] = ["fullscreen", "borderless", "windowed"]
const VALID_BATTLE_STYLES: Array[String] = ["realtime", "turn_based"]
const VALID_BOX_MODES: Array[String] = ["manual", "automatic"]
const PRESET_STANDARD: String = "standard"
const PRESET_RH_ARROWS: String = "right_handed_arrows"
const PRESET_RH_TWOHAND: String = "right_handed_twohand"
const VALID_CONTROL_PRESETS: Array[String] = [PRESET_STANDARD, PRESET_RH_ARROWS, PRESET_RH_TWOHAND]
const REBINDABLE_ACTIONS: Array[String] = [
	"move_up",
	"move_down",
	"move_left",
	"move_right",
	"interact",
	"ui_cancel",
	"sprint",
	"sneak",
	"bike_toggle",
	"move_1",
	"move_2",
	"move_3",
	"move_4",
	"dodge",
	"guard",
	"bench_1",
	"bench_2",
	"bench_3",
	"throw_ball",
	"battle_switch",
	"battle_toggle_auto",
	"battle_auto_manual",
	"tactical_swap",
	"open_map",
	"primal_awaken",
]

# --- [input_device] ---
var active_input_device: String = "keyboard" # "keyboard" | "gamepad"

# --- [audio] ---
var master_volume: float = 0.85
var bgm_volume: float = 0.75
var sfx_volume: float = 0.90
var cries_volume: float = 0.90

# --- [gameplay] ---
var text_speed: String = "normal"
var screen_shake_enabled: bool = true
var auto_save_enabled: bool = true
var nickname_prompt_enabled: bool = true
var send_to_amberbox_mode: String = "manual" # "manual" | "automatic"
var follow_partner_enabled: bool = true
var exp_share_enabled: bool = true
var auto_run_enabled: bool = false
var difficulty_mode: String = "STANDARD" # "STORY" | "STANDARD" | "HARD_MODE"
var control_preset: String = PRESET_STANDARD # "standard" | "right_handed_arrows" | "right_handed_twohand"
var soft_level_caps_enabled: bool = false
var minimal_grinding_enabled: bool = false
var battle_tutorial_prompts: bool = true
var game_speed_multiplier: float = 1.0 # 1.0 or 2.0 (toggled via Options or F2)
var instant_text_enabled: bool = false
var debug_force_dialogue_fast_forward: bool = false

# --- [battle] (PB Ranked Real-Time 1v1 & 2v2 / Classic Turn-Based Toggle) ---
var battle_style: String = "realtime" # "realtime" | "turn_based"
var dont_queue_presses: bool = false
var auto_attacks_enabled: bool = false
var auto_guard_enabled: bool = false
var start_in_manual: bool = true
var battle_camera_mode: String = "side" # "side" | "behind"
var calm_camera: bool = false
var battle_animations_enabled: bool = true

# --- [display] ---
var window_mode: String = "windowed" # "fullscreen" | "borderless" | "windowed"
var vsync_enabled: bool = true
var show_control_bar: bool = true

# --- [profile] ---
# Persists the player's chosen active avatar style ("scout_a" | "scout_b" | "chrono_tech")
# so towns, interiors, cutscenes, and battles stay 100% consistent across sessions.
var active_player_style: String = ""

# Compact top-left "2x >>" HUD indicator when 2x speed-up is active
var _speed_hud_layer: CanvasLayer = null
var _speed_hud_pill: PanelContainer = null

# Cached default control specs so reset_controls_to_default() is deterministic
var _default_control_specs: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_init_default_control_specs()
	_ensure_default_actions_exist()
	_build_speed_hud_pill()
	if not load_settings(SETTINGS_PATH):
		if not load_settings(LEGACY_SETTINGS_PATH):
			apply_audio_settings()
			apply_display_settings()
			_apply_default_controls()
	apply_base_time_scale()


# ==============================================================================
# Auto-Device Detection (Keyboard vs. Gamepad) & Live Prompt Lookup
# ==============================================================================

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			set_active_input_device("keyboard")
			if k.keycode == KEY_F2:
				toggle_game_speed(false)
				if AudioManager != null:
					AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
			elif k.keycode == KEY_F11 and (not OS.is_debug_build() or k.shift_pressed):
				toggle_fullscreen(true)
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			set_active_input_device("keyboard")
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			set_active_input_device("gamepad")
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) >= 0.45:
			set_active_input_device("gamepad")


func set_active_input_device(device: String) -> bool:
	var clean := "gamepad" if device.strip_edges().to_lower() == "gamepad" else "keyboard"
	if clean == active_input_device:
		return false
	active_input_device = clean
	input_device_changed.emit(active_input_device)
	return true


func get_gamepad_button_meta(button_index: int) -> Dictionary:
	match button_index:
		JOY_BUTTON_A:
			return { "label": "A", "shape": "circle", "color": Color(0.32, 0.94, 0.56) }
		JOY_BUTTON_B:
			return { "label": "B", "shape": "circle", "color": Color(0.98, 0.36, 0.42) }
		JOY_BUTTON_X:
			return { "label": "X", "shape": "circle", "color": Color(0.30, 0.86, 1.0) }
		JOY_BUTTON_Y:
			return { "label": "Y", "shape": "circle", "color": Color(1.0, 0.82, 0.26) }
		JOY_BUTTON_LEFT_SHOULDER:
			return { "label": "LB", "shape": "bumper", "color": Color(0.28, 0.92, 1.0) }
		JOY_BUTTON_RIGHT_SHOULDER:
			return { "label": "RB", "shape": "bumper", "color": Color(0.28, 0.92, 1.0) }
		JOY_BUTTON_BACK:
			return { "label": "VIEW", "shape": "bumper", "color": Color(0.76, 0.84, 0.96) }
		JOY_BUTTON_START:
			return { "label": "MENU", "shape": "bumper", "color": Color(0.76, 0.84, 0.96) }
		JOY_BUTTON_LEFT_STICK:
			return { "label": "L3", "shape": "circle", "color": Color(0.86, 0.72, 1.0) }
		JOY_BUTTON_RIGHT_STICK:
			return { "label": "R3", "shape": "circle", "color": Color(1.0, 0.76, 0.24) }
		JOY_BUTTON_DPAD_UP:
			return { "label": "D-UP", "shape": "bumper", "color": Color(0.78, 0.88, 0.96) }
		JOY_BUTTON_DPAD_DOWN:
			return { "label": "D-DN", "shape": "bumper", "color": Color(0.78, 0.88, 0.96) }
		JOY_BUTTON_DPAD_LEFT:
			return { "label": "D-LT", "shape": "bumper", "color": Color(0.78, 0.88, 0.96) }
		JOY_BUTTON_DPAD_RIGHT:
			return { "label": "D-RT", "shape": "bumper", "color": Color(0.78, 0.88, 0.96) }
		_:
			return { "label": "B%d" % button_index, "shape": "circle", "color": Color(0.68, 0.84, 0.98) }


func format_key_short_label(keycode: Key) -> String:
	match keycode:
		KEY_ESCAPE:
			return "ESC"
		KEY_ENTER, KEY_KP_ENTER:
			return "ENT"
		KEY_SPACE:
			return "SPC"
		KEY_TAB:
			return "TAB"
		KEY_SHIFT:
			return "SHF"
		KEY_CTRL:
			return "CTL"
		KEY_UP:
			return "UP"
		KEY_DOWN:
			return "DN"
		KEY_LEFT:
			return "LT"
		KEY_RIGHT:
			return "RT"
		_:
			var raw := OS.get_keycode_string(keycode).strip_edges().to_upper()
			return raw if not raw.is_empty() else "?"


func get_action_prompt_info(action_name: String, device_override: String = "") -> Dictionary:
	var dev := device_override.strip_edges().to_lower()
	if dev != "keyboard" and dev != "gamepad":
		dev = active_input_device
	var action := action_name.strip_edges()

	if InputMap.has_action(action):
		var events := InputMap.action_get_events(action)
		if dev == "gamepad":
			for ev in events:
				if ev is InputEventJoypadButton:
					var jb := ev as InputEventJoypadButton
					var meta := get_gamepad_button_meta(int(jb.button_index))
					return {
						"device": "gamepad",
						"label": str(meta["label"]),
						"shape": str(meta["shape"]),
						"color": meta["color"] as Color,
						"button_index": int(jb.button_index),
						"keycode": 0,
					}
				elif ev is InputEventJoypadMotion:
					var jm := ev as InputEventJoypadMotion
					var lbl := "LT" if jm.axis == JOY_AXIS_TRIGGER_LEFT else ("RT" if jm.axis == JOY_AXIS_TRIGGER_RIGHT else "LS")
					return {
						"device": "gamepad",
						"label": lbl,
						"shape": "bumper",
						"color": Color(1.0, 0.78, 0.24),
						"button_index": -1,
						"keycode": 0,
					}
		else:
			for ev in events:
				if ev is InputEventKey:
					var k := ev as InputEventKey
					var code: Key = k.keycode if k.keycode != KEY_NONE else k.physical_keycode
					if code != KEY_NONE:
						return {
							"device": "keyboard",
							"label": format_key_short_label(code),
							"shape": "keycap",
							"color": Color(0.24, 0.94, 1.0),
							"button_index": -1,
							"keycode": int(code),
						}

	return {
		"device": dev,
		"label": "",
		"shape": "circle" if dev == "gamepad" else "keycap",
		"color": Color(0.24, 0.94, 1.0),
		"button_index": -1,
		"keycode": 0,
	}


# ==============================================================================
# Audio Bus Management & Immediate Volume Application
# ==============================================================================

func _ensure_audio_buses() -> void:
	for bus_name in ["BGM", "SFX", "Ambient", "Cries"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var new_idx: int = AudioServer.bus_count
			AudioServer.add_bus(new_idx)
			AudioServer.set_bus_name(new_idx, bus_name)
			AudioServer.set_bus_send(new_idx, "Master")


func apply_audio_settings() -> void:
	_ensure_audio_buses()
	_apply_bus_volume("Master", master_volume)
	_apply_bus_volume("BGM", bgm_volume)
	_apply_bus_volume("SFX", sfx_volume)
	_apply_bus_volume("Ambient", sfx_volume)
	_apply_bus_volume("Cries", cries_volume)


func _apply_bus_volume(bus_name: String, linear_vol: float) -> void:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx < 0:
		return
	var clamped: float = clampf(linear_vol, 0.0, 1.0)
	var muted: bool = clamped <= 0.005
	AudioServer.set_bus_mute(bus_idx, muted)
	if not muted:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(clamped))
	else:
		AudioServer.set_bus_volume_db(bus_idx, -80.0)


func set_master_volume(val: float, auto_save: bool = false) -> void:
	master_volume = clampf(val, 0.0, 1.0)
	apply_audio_settings()
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_bgm_volume(val: float, auto_save: bool = false) -> void:
	bgm_volume = clampf(val, 0.0, 1.0)
	apply_audio_settings()
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_sfx_volume(val: float, auto_save: bool = false) -> void:
	sfx_volume = clampf(val, 0.0, 1.0)
	apply_audio_settings()
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_cries_volume(val: float, auto_save: bool = false) -> void:
	cries_volume = clampf(val, 0.0, 1.0)
	apply_audio_settings()
	settings_changed.emit()
	if auto_save:
		save_settings()


# ==============================================================================
# Gameplay Settings Helpers
# ==============================================================================

func set_text_speed(speed_name: String, auto_save: bool = false) -> void:
	var clean := speed_name.strip_edges().to_lower()
	if not VALID_TEXT_SPEEDS.has(clean):
		return
	text_speed = clean
	instant_text_enabled = (clean == "instant")
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_screen_shake_enabled(enabled: bool, auto_save: bool = false) -> void:
	screen_shake_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_auto_save_enabled(enabled: bool, auto_save: bool = false) -> void:
	auto_save_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_nickname_prompt_enabled(enabled: bool, auto_save: bool = false) -> void:
	nickname_prompt_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_send_to_amberbox_mode(mode_name: String, auto_save: bool = false) -> void:
	var clean := mode_name.strip_edges().to_lower()
	send_to_amberbox_mode = "automatic" if clean == "automatic" else "manual"
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_follow_partner_enabled(enabled: bool, auto_save: bool = false) -> void:
	follow_partner_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_exp_share_enabled(enabled: bool, auto_save: bool = false) -> void:
	exp_share_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_auto_run_enabled(enabled: bool, auto_save: bool = false) -> void:
	auto_run_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func toggle_auto_run(auto_save: bool = true) -> bool:
	set_auto_run_enabled(not auto_run_enabled, auto_save)
	return auto_run_enabled


func set_difficulty_mode(mode: String, auto_save: bool = false) -> void:
	var clean := DifficultyManager.sanitize_difficulty(mode)
	difficulty_mode = clean
	if GameState != null:
		GameState.difficulty_mode = clean
	settings_changed.emit()
	if auto_save:
		save_settings()


static func sanitize_control_preset(raw: String) -> String:
	var clean := raw.strip_edges().to_lower()
	if clean in [PRESET_RH_ARROWS, "rh_arrows", "arrows"]:
		return PRESET_RH_ARROWS
	if clean in [PRESET_RH_TWOHAND, "rh_twohand", "rh_jkli", "jkli"]:
		return PRESET_RH_TWOHAND
	return PRESET_STANDARD


func get_control_preset_label(preset_id: String = "") -> String:
	var p := sanitize_control_preset(preset_id if not preset_id.is_empty() else control_preset)
	match p:
		PRESET_RH_ARROWS:
			return "RH ARROWS"
		PRESET_RH_TWOHAND:
			return "RH JKLI"
		_:
			return "STANDARD"


func get_control_preset_description(preset_id: String = "") -> String:
	var p := sanitize_control_preset(preset_id if not preset_id.is_empty() else control_preset)
	match p:
		PRESET_RH_ARROWS:
			return "Arrows move · Q/W/E/R moves · Space Dodge · A Guard · F Primal"
		PRESET_RH_TWOHAND:
			return "WASD move · J/K/L/I moves · U Dodge · O Guard · P Primal · H Ball"
		_:
			return "WASD/Arrows move · 1-4 moves · Space Dodge · Shift/G Guard · R Primal"


func get_preset_control_specs(preset_id: String) -> Dictionary:
	var p := sanitize_control_preset(preset_id)
	var specs: Dictionary = _default_control_specs.duplicate(true)
	if p == PRESET_RH_ARROWS:
		specs["move_up"] = [
			{ "type": "key", "keycode": KEY_UP },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_UP },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_Y, "axis_value": -1.0 },
		]
		specs["move_down"] = [
			{ "type": "key", "keycode": KEY_DOWN },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_DOWN },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_Y, "axis_value": 1.0 },
		]
		specs["move_left"] = [
			{ "type": "key", "keycode": KEY_LEFT },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_LEFT },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_X, "axis_value": -1.0 },
		]
		specs["move_right"] = [
			{ "type": "key", "keycode": KEY_RIGHT },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_RIGHT },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_X, "axis_value": 1.0 },
		]
		specs["interact"] = [
			{ "type": "key", "keycode": KEY_ENTER },
			{ "type": "key", "keycode": KEY_Z },
			{ "type": "key", "keycode": KEY_SPACE },
			{ "type": "joy_button", "button_index": JOY_BUTTON_A },
		]
		specs["move_1"] = [
			{ "type": "key", "keycode": KEY_Q },
			{ "type": "key", "keycode": KEY_1 },
			{ "type": "joy_button", "button_index": JOY_BUTTON_Y },
		]
		specs["move_2"] = [
			{ "type": "key", "keycode": KEY_W },
			{ "type": "key", "keycode": KEY_2 },
			{ "type": "joy_button", "button_index": JOY_BUTTON_X },
		]
		specs["move_3"] = [
			{ "type": "key", "keycode": KEY_E },
			{ "type": "key", "keycode": KEY_3 },
			{ "type": "joy_button", "button_index": JOY_BUTTON_A },
		]
		specs["move_4"] = [
			{ "type": "key", "keycode": KEY_R },
			{ "type": "key", "keycode": KEY_4 },
			{ "type": "joy_axis", "axis": JOY_AXIS_TRIGGER_RIGHT, "axis_value": 1.0 },
		]
		specs["dodge"] = [
			{ "type": "key", "keycode": KEY_SPACE },
			{ "type": "joy_button", "button_index": JOY_BUTTON_B },
		]
		specs["guard"] = [
			{ "type": "key", "keycode": KEY_A },
			{ "type": "key", "keycode": KEY_SHIFT },
			{ "type": "joy_axis", "axis": JOY_AXIS_TRIGGER_LEFT, "axis_value": 1.0 },
		]
		specs["primal_awaken"] = [
			{ "type": "key", "keycode": KEY_F },
			{ "type": "joy_button", "button_index": JOY_BUTTON_RIGHT_STICK },
		]
		specs["bench_1"] = [{ "type": "key", "keycode": KEY_Z }]
		specs["bench_2"] = [{ "type": "key", "keycode": KEY_X }]
		specs["bench_3"] = [{ "type": "key", "keycode": KEY_C }]
		specs["throw_ball"] = [{ "type": "key", "keycode": KEY_T }]
		specs["battle_toggle_auto"] = [
			{ "type": "key", "keycode": KEY_V },
			{ "type": "key", "keycode": KEY_M },
			{ "type": "joy_button", "button_index": JOY_BUTTON_START },
		]
		specs["battle_auto_manual"] = specs["battle_toggle_auto"].duplicate(true)
	elif p == PRESET_RH_TWOHAND:
		specs["move_up"] = [
			{ "type": "key", "keycode": KEY_W },
			{ "type": "key", "keycode": KEY_UP },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_UP },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_Y, "axis_value": -1.0 },
		]
		specs["move_down"] = [
			{ "type": "key", "keycode": KEY_S },
			{ "type": "key", "keycode": KEY_DOWN },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_DOWN },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_Y, "axis_value": 1.0 },
		]
		specs["move_left"] = [
			{ "type": "key", "keycode": KEY_A },
			{ "type": "key", "keycode": KEY_LEFT },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_LEFT },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_X, "axis_value": -1.0 },
		]
		specs["move_right"] = [
			{ "type": "key", "keycode": KEY_D },
			{ "type": "key", "keycode": KEY_RIGHT },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_RIGHT },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_X, "axis_value": 1.0 },
		]
		specs["interact"] = [
			{ "type": "key", "keycode": KEY_J },
			{ "type": "key", "keycode": KEY_E },
			{ "type": "key", "keycode": KEY_ENTER },
			{ "type": "joy_button", "button_index": JOY_BUTTON_A },
		]
		specs["move_1"] = [
			{ "type": "key", "keycode": KEY_J },
			{ "type": "key", "keycode": KEY_1 },
			{ "type": "joy_button", "button_index": JOY_BUTTON_Y },
		]
		specs["move_2"] = [
			{ "type": "key", "keycode": KEY_K },
			{ "type": "key", "keycode": KEY_2 },
			{ "type": "joy_button", "button_index": JOY_BUTTON_X },
		]
		specs["move_3"] = [
			{ "type": "key", "keycode": KEY_L },
			{ "type": "key", "keycode": KEY_3 },
			{ "type": "joy_button", "button_index": JOY_BUTTON_A },
		]
		specs["move_4"] = [
			{ "type": "key", "keycode": KEY_I },
			{ "type": "key", "keycode": KEY_4 },
			{ "type": "joy_axis", "axis": JOY_AXIS_TRIGGER_RIGHT, "axis_value": 1.0 },
		]
		specs["dodge"] = [
			{ "type": "key", "keycode": KEY_U },
			{ "type": "key", "keycode": KEY_SPACE },
			{ "type": "joy_button", "button_index": JOY_BUTTON_B },
		]
		specs["guard"] = [
			{ "type": "key", "keycode": KEY_O },
			{ "type": "key", "keycode": KEY_SHIFT },
			{ "type": "joy_axis", "axis": JOY_AXIS_TRIGGER_LEFT, "axis_value": 1.0 },
		]
		specs["primal_awaken"] = [
			{ "type": "key", "keycode": KEY_P },
			{ "type": "joy_button", "button_index": JOY_BUTTON_RIGHT_STICK },
		]
		specs["bench_1"] = [{ "type": "key", "keycode": KEY_7 }]
		specs["bench_2"] = [{ "type": "key", "keycode": KEY_8 }]
		specs["bench_3"] = [{ "type": "key", "keycode": KEY_9 }]
		specs["throw_ball"] = [{ "type": "key", "keycode": KEY_H }]
		specs["battle_toggle_auto"] = [
			{ "type": "key", "keycode": KEY_M },
			{ "type": "joy_button", "button_index": JOY_BUTTON_START },
		]
		specs["battle_auto_manual"] = specs["battle_toggle_auto"].duplicate(true)
	return specs


func apply_control_preset(preset_id: String, auto_save: bool = false) -> String:
	var clean := sanitize_control_preset(preset_id)
	control_preset = clean
	var specs := get_preset_control_specs(clean)
	_ensure_ui_gamepad_defaults()
	for action in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		_apply_specs_to_action(action, specs.get(action, _default_control_specs.get(action, [])) as Array)
		if action in ["move_up", "move_down", "move_left", "move_right"]:
			InputMap.action_set_deadzone(action, 0.25)
		elif action in ["guard", "move_4", "sneak"]:
			InputMap.action_set_deadzone(action, 0.45)
	for action in REBINDABLE_ACTIONS:
		controls_changed.emit(action)
	settings_changed.emit()
	if auto_save:
		save_settings()
	return clean


func cycle_control_preset(auto_save: bool = false) -> String:
	var idx := maxi(0, VALID_CONTROL_PRESETS.find(control_preset))
	var next_p := VALID_CONTROL_PRESETS[(idx + 1) % VALID_CONTROL_PRESETS.size()]
	return apply_control_preset(next_p, auto_save)


func is_keycode_bound_to_battle_action(keycode: int, exclude_action: String = "") -> bool:
	var battle_acts: PackedStringArray = [
		"move_1", "move_2", "move_3", "move_4",
		"dodge", "guard", "primal_awaken",
		"bench_1", "bench_2", "bench_3", "throw_ball",
		"battle_toggle_auto", "battle_switch",
	]
	for act in battle_acts:
		if act == exclude_action or not InputMap.has_action(act):
			continue
		for ev in InputMap.action_get_events(act):
			if ev is InputEventKey:
				var ek := ev as InputEventKey
				var code := int(ek.keycode if ek.keycode != KEY_NONE else ek.physical_keycode)
				if code == keycode:
					return true
	return false


func set_soft_level_caps_enabled(enabled: bool, auto_save: bool = false) -> void:
	soft_level_caps_enabled = enabled
	if GameState != null:
		GameState.soft_level_caps_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_minimal_grinding_enabled(enabled: bool, auto_save: bool = false) -> void:
	minimal_grinding_enabled = enabled
	if GameState != null:
		GameState.minimal_grinding_enabled = enabled
		if GameState.has_method("recalculate_all_owned_stats"):
			GameState.recalculate_all_owned_stats()
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_window_mode(mode_name: String, auto_save: bool = false) -> void:
	var clean := mode_name.strip_edges().to_lower()
	if not VALID_WINDOW_MODES.has(clean):
		clean = "windowed"
	window_mode = clean
	apply_display_settings()
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_vsync_enabled(enabled: bool, auto_save: bool = false) -> void:
	vsync_enabled = enabled
	apply_display_settings()
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_show_control_bar(enabled: bool, auto_save: bool = false) -> void:
	show_control_bar = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_active_player_style(style: String, auto_save: bool = false) -> void:
	var clean := style.strip_edges().to_lower()
	if clean.is_empty():
		return
	active_player_style = clean
	if GameState != null:
		GameState.trainer_style = clean
	settings_changed.emit()
	if auto_save:
		save_settings()


func toggle_fullscreen(auto_save: bool = true) -> String:
	window_mode = "windowed" if window_mode == "fullscreen" else "fullscreen"
	apply_display_settings()
	settings_changed.emit()
	if auto_save:
		save_settings()
	return window_mode


func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	)
	match window_mode:
		"fullscreen":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			_clamp_windowed_bounds_to_usable_screen()


func _clamp_windowed_bounds_to_usable_screen() -> void:
	## Prevents 1152x720 default window from clipping off 1080p@150%-DPI / 1366x768 displays!
	if DisplayServer.get_name() == "headless":
		return
	var scr_idx: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(scr_idx)
	if usable.size.x <= 384 or usable.size.y <= 240:
		return
	var cur_size: Vector2i = DisplayServer.window_get_size()
	# Reserve small room for Windows title bar + window borders (~42px vertical, 16px horizontal)
	var max_w: int = maxi(384, usable.size.x - 16)
	var max_h: int = maxi(240, usable.size.y - 44)
	if cur_size.x > max_w or cur_size.y > max_h:
		var scale_x: int = maxi(1, int(max_w / 384))
		var scale_y: int = maxi(1, int(max_h / 240))
		var best_scale: int = clampi(mini(scale_x, scale_y), 1, 4)
		var target_size := Vector2i(384 * best_scale, 240 * best_scale)
		DisplayServer.window_set_size(target_size)
		var centered_pos := Vector2i(
			usable.position.x + maxi(0, int((usable.size.x - target_size.x) / 2)),
			usable.position.y + maxi(0, int((usable.size.y - target_size.y) / 2))
		)
		DisplayServer.window_set_position(centered_pos)
	else:
		# Ensure even a fitting window never opens with its bottom or right edge pushed offscreen
		var cur_pos: Vector2i = DisplayServer.window_get_position()
		var clamped_x := clampi(cur_pos.x, usable.position.x, maxi(usable.position.x, usable.position.x + usable.size.x - cur_size.x))
		var clamped_y := clampi(cur_pos.y, usable.position.y, maxi(usable.position.y, usable.position.y + usable.size.y - cur_size.y))
		if clamped_x != cur_pos.x or clamped_y != cur_pos.y:
			DisplayServer.window_set_position(Vector2i(clamped_x, clamped_y))


func reset_all_to_defaults(auto_save: bool = true) -> void:
	master_volume = 0.85
	bgm_volume = 0.75
	sfx_volume = 0.90
	cries_volume = 0.90
	text_speed = "normal"
	screen_shake_enabled = true
	auto_save_enabled = true
	nickname_prompt_enabled = true
	send_to_amberbox_mode = "manual"
	follow_partner_enabled = true
	exp_share_enabled = true
	auto_run_enabled = false
	difficulty_mode = "STANDARD"
	control_preset = PRESET_STANDARD
	soft_level_caps_enabled = false
	minimal_grinding_enabled = false
	battle_tutorial_prompts = true
	game_speed_multiplier = 1.0
	instant_text_enabled = false
	dont_queue_presses = false
	auto_attacks_enabled = false
	auto_guard_enabled = false
	start_in_manual = true
	battle_camera_mode = "side"
	calm_camera = false
	battle_animations_enabled = true
	battle_style = "realtime"
	window_mode = "windowed"
	vsync_enabled = true
	show_control_bar = true
	_apply_default_controls()
	apply_audio_settings()
	apply_display_settings()
	apply_base_time_scale()
	for action in REBINDABLE_ACTIONS:
		controls_changed.emit(action)
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_battle_tutorial_prompts(enabled: bool, auto_save: bool = false) -> void:
	battle_tutorial_prompts = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func get_base_time_scale() -> float:
	return 2.0 if game_speed_multiplier >= 1.5 else 1.0


func apply_base_time_scale() -> void:
	Engine.time_scale = get_base_time_scale()
	_refresh_speed_hud_pill()


func set_game_speed_multiplier(mult: float, auto_save: bool = false) -> float:
	var snapped: float = 2.0 if mult >= 1.5 else 1.0
	var changed: bool = absf(game_speed_multiplier - snapped) > 0.01
	game_speed_multiplier = snapped
	# Only overwrite Engine.time_scale immediately when not inside an active slow-mo / hit-stop window
	if Engine.time_scale >= 0.5:
		Engine.time_scale = game_speed_multiplier
	_refresh_speed_hud_pill()
	if changed:
		game_speed_changed.emit(game_speed_multiplier)
	settings_changed.emit()
	if auto_save:
		save_settings()
	return game_speed_multiplier


func toggle_game_speed(auto_save: bool = false) -> float:
	var next_mult: float = 1.0 if game_speed_multiplier >= 1.5 else 2.0
	return set_game_speed_multiplier(next_mult, auto_save)


func set_instant_text_enabled(enabled: bool, auto_save: bool = false) -> void:
	instant_text_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_dont_queue_presses(enabled: bool, auto_save: bool = false) -> void:
	dont_queue_presses = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_auto_attacks_enabled(enabled: bool, auto_save: bool = false) -> void:
	auto_attacks_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_auto_guard_enabled(enabled: bool, auto_save: bool = false) -> void:
	auto_guard_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_start_in_manual(enabled: bool, auto_save: bool = false) -> void:
	start_in_manual = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_battle_camera_mode(mode_name: String, auto_save: bool = false) -> void:
	var clean := mode_name.strip_edges().to_lower()
	battle_camera_mode = "behind" if clean == "behind" else "side"
	settings_changed.emit()
	if auto_save:
		save_settings()


func toggle_battle_camera_mode(auto_save: bool = false) -> String:
	set_battle_camera_mode("behind" if battle_camera_mode == "side" else "side", auto_save)
	return battle_camera_mode


func set_calm_camera(enabled: bool, auto_save: bool = false) -> void:
	calm_camera = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func set_battle_animations_enabled(enabled: bool, auto_save: bool = false) -> void:
	battle_animations_enabled = enabled
	settings_changed.emit()
	if auto_save:
		save_settings()


func is_turn_based_battle() -> bool:
	return battle_style == "turn_based"


func set_battle_style(style_name: String, auto_save: bool = false) -> void:
	var clean := style_name.strip_edges().to_lower()
	var next_style := "turn_based" if clean in ["turn_based", "classic", "turn", "tb"] else "realtime"
	if battle_style != next_style:
		battle_style = next_style
		battle_style_changed.emit(battle_style)
	settings_changed.emit()
	if auto_save:
		save_settings()


func toggle_battle_style(auto_save: bool = false) -> String:
	set_battle_style("realtime" if battle_style == "turn_based" else "turn_based", auto_save)
	return battle_style


func is_instant_text_active() -> bool:
	return instant_text_enabled or text_speed == "instant"


func get_speed_hud_pill() -> PanelContainer:
	return _speed_hud_pill


func _build_speed_hud_pill() -> void:
	if is_instance_valid(_speed_hud_layer):
		return
	_speed_hud_layer = CanvasLayer.new()
	_speed_hud_layer.name = "SpeedUpHUDLayer"
	_speed_hud_layer.layer = 98
	_speed_hud_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_speed_hud_layer)

	_speed_hud_pill = PanelContainer.new()
	_speed_hud_pill.name = "SpeedUpPill"
	_speed_hud_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_speed_hud_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_hud_pill.position = Vector2(6.0, 6.0)
	_speed_hud_pill.visible = false

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.12, 0.92)
	style.border_color = Color("#FFB020")
	style.anti_aliasing = false
	style.set_border_width_all(1)
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	_speed_hud_pill.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.name = "SpeedLabel"
	lbl.text = "2x >>"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color("#FFB020"))
	_speed_hud_pill.add_child(lbl)

	_speed_hud_layer.add_child(_speed_hud_pill)


func _refresh_speed_hud_pill() -> void:
	if not is_instance_valid(_speed_hud_pill):
		return
	_speed_hud_pill.visible = game_speed_multiplier >= 1.5


func is_dialogue_fast_forward_held() -> bool:
	## Hold Shift or Cancel (Esc / X / ui_cancel / Gamepad B) while typing to skim at 2.5x CPS.
	if debug_force_dialogue_fast_forward:
		return true
	if Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_X):
		return true
	if InputMap.has_action("ui_cancel") and Input.is_action_pressed("ui_cancel"):
		return true
	if Input.is_joy_button_pressed(0, JOY_BUTTON_B):
		return true
	return false


func get_dialogue_fast_forward_mult() -> float:
	return DIALOGUE_FAST_FORWARD_MULT if is_dialogue_fast_forward_held() else 1.0


func get_typewriter_cps() -> float:
	if is_instant_text_active():
		return 0.0
	match text_speed:
		"slow":
			return 20.0
		"fast":
			return 56.0
		"instant":
			return 0.0
		_:
			return 28.0


func to_dict() -> Dictionary:
	return {
		"master_volume": master_volume,
		"bgm_volume": bgm_volume,
		"sfx_volume": sfx_volume,
		"cries_volume": cries_volume,
		"text_speed": text_speed,
		"screen_shake_enabled": screen_shake_enabled,
		"auto_save_enabled": auto_save_enabled,
		"nickname_prompt_enabled": nickname_prompt_enabled,
		"send_to_amberbox_mode": send_to_amberbox_mode,
		"follow_partner_enabled": follow_partner_enabled,
		"exp_share_enabled": exp_share_enabled,
		"auto_run_enabled": auto_run_enabled,
		"difficulty_mode": difficulty_mode,
		"soft_level_caps_enabled": soft_level_caps_enabled,
		"minimal_grinding_enabled": minimal_grinding_enabled,
		"battle_tutorial_prompts": battle_tutorial_prompts,
		"game_speed_multiplier": game_speed_multiplier,
		"instant_text_enabled": instant_text_enabled,
		"dont_queue_presses": dont_queue_presses,
		"auto_attacks_enabled": auto_attacks_enabled,
		"auto_guard_enabled": auto_guard_enabled,
		"start_in_manual": start_in_manual,
		"battle_camera_mode": battle_camera_mode,
		"calm_camera": calm_camera,
		"window_mode": window_mode,
		"vsync_enabled": vsync_enabled,
		"show_control_bar": show_control_bar,
	}


func apply_from_dict(values: Dictionary, auto_save: bool = false) -> void:
	if values.has("master_volume"):
		master_volume = clampf(float(values["master_volume"]), 0.0, 1.0)
	if values.has("bgm_volume"):
		bgm_volume = clampf(float(values["bgm_volume"]), 0.0, 1.0)
	if values.has("sfx_volume"):
		sfx_volume = clampf(float(values["sfx_volume"]), 0.0, 1.0)
	if values.has("cries_volume"):
		cries_volume = clampf(float(values["cries_volume"]), 0.0, 1.0)
	if values.has("text_speed"):
		var spd := str(values["text_speed"]).strip_edges().to_lower()
		if VALID_TEXT_SPEEDS.has(spd):
			text_speed = spd
	if values.has("screen_shake_enabled"):
		screen_shake_enabled = bool(values["screen_shake_enabled"])
	if values.has("auto_save_enabled"):
		auto_save_enabled = bool(values["auto_save_enabled"])
	if values.has("nickname_prompt_enabled"):
		nickname_prompt_enabled = bool(values["nickname_prompt_enabled"])
	if values.has("send_to_amberbox_mode"):
		var bm := str(values["send_to_amberbox_mode"]).strip_edges().to_lower()
		send_to_amberbox_mode = "automatic" if bm == "automatic" else "manual"
	if values.has("follow_partner_enabled"):
		follow_partner_enabled = bool(values["follow_partner_enabled"])
	if values.has("exp_share_enabled"):
		exp_share_enabled = bool(values["exp_share_enabled"])
	if values.has("auto_run_enabled"):
		auto_run_enabled = bool(values["auto_run_enabled"])
	if values.has("difficulty_mode"):
		difficulty_mode = DifficultyManager.sanitize_difficulty(str(values["difficulty_mode"]))
	if values.has("soft_level_caps_enabled"):
		soft_level_caps_enabled = bool(values["soft_level_caps_enabled"])
	if values.has("minimal_grinding_enabled"):
		minimal_grinding_enabled = bool(values["minimal_grinding_enabled"])
		if GameState != null:
			GameState.minimal_grinding_enabled = minimal_grinding_enabled
			if GameState.has_method("recalculate_all_owned_stats"):
				GameState.recalculate_all_owned_stats()
	if values.has("battle_tutorial_prompts"):
		battle_tutorial_prompts = bool(values["battle_tutorial_prompts"])
	if values.has("instant_text_enabled"):
		instant_text_enabled = bool(values["instant_text_enabled"])
	if values.has("dont_queue_presses"):
		dont_queue_presses = bool(values["dont_queue_presses"])
	if values.has("auto_attacks_enabled"):
		auto_attacks_enabled = bool(values["auto_attacks_enabled"])
	if values.has("auto_guard_enabled"):
		auto_guard_enabled = bool(values["auto_guard_enabled"])
	if values.has("start_in_manual"):
		start_in_manual = bool(values["start_in_manual"])
	if values.has("battle_camera_mode"):
		var cam := str(values["battle_camera_mode"]).strip_edges().to_lower()
		battle_camera_mode = "behind" if cam == "behind" else "side"
	if values.has("calm_camera"):
		calm_camera = bool(values["calm_camera"])
	if values.has("window_mode"):
		var wm := str(values["window_mode"]).strip_edges().to_lower()
		if VALID_WINDOW_MODES.has(wm):
			window_mode = wm
	if values.has("vsync_enabled"):
		vsync_enabled = bool(values["vsync_enabled"])
	if values.has("show_control_bar"):
		show_control_bar = bool(values["show_control_bar"])
	if values.has("game_speed_multiplier"):
		var mult := 2.0 if float(values["game_speed_multiplier"]) >= 1.5 else 1.0
		var changed := absf(game_speed_multiplier - mult) > 0.01
		game_speed_multiplier = mult
		if Engine.time_scale >= 0.5:
			Engine.time_scale = game_speed_multiplier
		_refresh_speed_hud_pill()
		if changed:
			game_speed_changed.emit(game_speed_multiplier)

	apply_audio_settings()
	apply_display_settings()
	settings_changed.emit()
	if auto_save:
		save_settings()


# ==============================================================================
# Custom InputMap Controls Persistence & Reset
# ==============================================================================

func _init_default_control_specs() -> void:
	_default_control_specs = {
		"move_up": [
			{ "type": "key", "keycode": KEY_W },
			{ "type": "key", "keycode": KEY_UP },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_UP },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_Y, "axis_value": -1.0 },
		],
		"move_down": [
			{ "type": "key", "keycode": KEY_S },
			{ "type": "key", "keycode": KEY_DOWN },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_DOWN },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_Y, "axis_value": 1.0 },
		],
		"move_left": [
			{ "type": "key", "keycode": KEY_A },
			{ "type": "key", "keycode": KEY_LEFT },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_LEFT },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_X, "axis_value": -1.0 },
		],
		"move_right": [
			{ "type": "key", "keycode": KEY_D },
			{ "type": "key", "keycode": KEY_RIGHT },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_RIGHT },
			{ "type": "joy_axis", "axis": JOY_AXIS_LEFT_X, "axis_value": 1.0 },
		],
		"interact": [
			{ "type": "key", "keycode": KEY_E },
			{ "type": "key", "keycode": KEY_Z },
			{ "type": "key", "keycode": KEY_ENTER },
			{ "type": "joy_button", "button_index": JOY_BUTTON_A },
		],
		"ui_cancel": [
			{ "type": "key", "keycode": KEY_ESCAPE },
			{ "type": "key", "keycode": KEY_X },
			{ "type": "joy_button", "button_index": JOY_BUTTON_B },
		],
		"sprint": [
			{ "type": "key", "keycode": KEY_SHIFT },
			{ "type": "joy_button", "button_index": JOY_BUTTON_B },
		],
		"sneak": [
			{ "type": "key", "keycode": KEY_CTRL },
			{ "type": "key", "keycode": KEY_C },
			{ "type": "joy_button", "button_index": JOY_BUTTON_LEFT_STICK },
			{ "type": "joy_axis", "axis": JOY_AXIS_TRIGGER_LEFT, "axis_value": 1.0 },
		],
		"bike_toggle": [
			{ "type": "key", "keycode": KEY_B },
			{ "type": "joy_button", "button_index": JOY_BUTTON_Y },
		],
		"open_map": [
			{ "type": "key", "keycode": KEY_M },
			{ "type": "joy_button", "button_index": JOY_BUTTON_BACK },
		],
		"primal_awaken": [
			{ "type": "key", "keycode": KEY_R },
			{ "type": "joy_button", "button_index": JOY_BUTTON_RIGHT_STICK },
		],
		"dodge": [
			{ "type": "key", "keycode": KEY_SPACE },
			{ "type": "joy_button", "button_index": JOY_BUTTON_B },
		],
		"guard": [
			{ "type": "key", "keycode": KEY_SHIFT },
			{ "type": "key", "keycode": KEY_G },
			{ "type": "joy_axis", "axis": JOY_AXIS_TRIGGER_LEFT, "axis_value": 1.0 },
		],
		"bench_1": [
			{ "type": "key", "keycode": KEY_Z },
		],
		"bench_2": [
			{ "type": "key", "keycode": KEY_X },
		],
		"bench_3": [
			{ "type": "key", "keycode": KEY_C },
		],
		"throw_ball": [
			{ "type": "key", "keycode": KEY_T },
			{ "type": "key", "keycode": KEY_N },
			{ "type": "joy_button", "button_index": JOY_BUTTON_DPAD_UP },
		],
		"battle_switch": [
			{ "type": "key", "keycode": KEY_TAB },
			{ "type": "joy_button", "button_index": JOY_BUTTON_LEFT_SHOULDER },
		],
		"battle_toggle_auto": [
			{ "type": "key", "keycode": KEY_M },
			{ "type": "joy_button", "button_index": JOY_BUTTON_START },
		],
		"battle_auto_manual": [
			{ "type": "key", "keycode": KEY_M },
			{ "type": "joy_button", "button_index": JOY_BUTTON_START },
		],
		"tactical_swap": [
			{ "type": "key", "keycode": KEY_TAB },
			{ "type": "joy_button", "button_index": JOY_BUTTON_LEFT_SHOULDER },
		],
		"move_1": [
			{ "type": "key", "keycode": KEY_1 },
			{ "type": "joy_button", "button_index": JOY_BUTTON_Y },
		],
		"move_2": [
			{ "type": "key", "keycode": KEY_2 },
			{ "type": "joy_button", "button_index": JOY_BUTTON_X },
		],
		"move_3": [
			{ "type": "key", "keycode": KEY_3 },
			{ "type": "joy_button", "button_index": JOY_BUTTON_A },
		],
		"move_4": [
			{ "type": "key", "keycode": KEY_4 },
			{ "type": "joy_axis", "axis": JOY_AXIS_TRIGGER_RIGHT, "axis_value": 1.0 },
		],
	}


func _ensure_ui_gamepad_defaults() -> void:
	# Ensure built-in UI actions always accept standard gamepad confirm/dpad/stick inputs cleanly.
	if InputMap.has_action("ui_accept"):
		var has_joy_a := false
		for ev in InputMap.action_get_events("ui_accept"):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_A:
				has_joy_a = true
				break
		if not has_joy_a:
			var ja := InputEventJoypadButton.new()
			ja.button_index = JOY_BUTTON_A
			InputMap.action_add_event("ui_accept", ja)
	var ui_dir_specs := {
		"ui_up": [JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0],
		"ui_down": [JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0],
		"ui_left": [JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0],
		"ui_right": [JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0],
	}
	for act in ui_dir_specs.keys():
		if not InputMap.has_action(act):
			continue
		var spec: Array = ui_dir_specs[act] as Array
		var has_dp := false
		var has_ax := false
		for ev in InputMap.action_get_events(act):
			if ev is InputEventJoypadButton and int((ev as InputEventJoypadButton).button_index) == int(spec[0]):
				has_dp = true
			elif ev is InputEventJoypadMotion and int((ev as InputEventJoypadMotion).axis) == int(spec[1]) and signf((ev as InputEventJoypadMotion).axis_value) == signf(float(spec[2])):
				has_ax = true
		if not has_dp:
			var jb := InputEventJoypadButton.new()
			jb.button_index = int(spec[0]) as JoyButton
			InputMap.action_add_event(act, jb)
		if not has_ax:
			var jm := InputEventJoypadMotion.new()
			jm.axis = int(spec[1]) as JoyAxis
			jm.axis_value = float(spec[2])
			InputMap.action_add_event(act, jm)
		InputMap.action_set_deadzone(act, 0.35)


func _ensure_default_actions_exist() -> void:
	_ensure_ui_gamepad_defaults()
	for action in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var existing := InputMap.action_get_events(action)
		if existing.is_empty():
			_apply_specs_to_action(action, _default_control_specs.get(action, []) as Array)
		else:
			# Merge any missing default gamepad bindings into keyboard-only project.godot actions
			var has_joy := false
			for ev in existing:
				if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
					has_joy = true
					break
			if not has_joy:
				for raw_spec in (_default_control_specs.get(action, []) as Array):
					if raw_spec is Dictionary and str((raw_spec as Dictionary).get("type", "")) in ["joy_button", "joy_axis"]:
						var jev := _deserialize_input_event(raw_spec)
						if jev != null:
							InputMap.action_add_event(action, jev)
		if action in ["move_up", "move_down", "move_left", "move_right"]:
			InputMap.action_set_deadzone(action, 0.25)
		elif action in ["guard", "move_4", "sneak"]:
			InputMap.action_set_deadzone(action, 0.45)


func _apply_default_controls() -> void:
	_ensure_ui_gamepad_defaults()
	for action in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		_apply_specs_to_action(action, _default_control_specs.get(action, []) as Array)
		if action in ["move_up", "move_down", "move_left", "move_right"]:
			InputMap.action_set_deadzone(action, 0.25)
		elif action in ["guard", "move_4", "sneak"]:
			InputMap.action_set_deadzone(action, 0.45)


func reset_controls_to_default(auto_save: bool = false) -> void:
	control_preset = PRESET_STANDARD
	_apply_default_controls()
	for action in REBINDABLE_ACTIONS:
		controls_changed.emit(action)
	settings_changed.emit()
	if auto_save:
		save_settings()


func rebind_action(action_name: String, new_event: InputEvent, replace_all: bool = true, auto_save: bool = false) -> bool:
	var action := action_name.strip_edges()
	if not REBINDABLE_ACTIONS.has(action) or new_event == null:
		return false
	if not (new_event is InputEventKey or new_event is InputEventJoypadButton):
		return false

	if not InputMap.has_action(action):
		InputMap.add_action(action)

	if replace_all:
		InputMap.action_erase_events(action)
	else:
		# Replace only matching device type (key replaces key, joypad replaces joypad)
		var existing := InputMap.action_get_events(action)
		for ev in existing:
			if (new_event is InputEventKey and ev is InputEventKey) or (new_event is InputEventJoypadButton and ev is InputEventJoypadButton):
				InputMap.action_erase_event(action, ev)

	InputMap.action_add_event(action, new_event.duplicate())
	controls_changed.emit(action)
	settings_changed.emit()
	if auto_save:
		save_settings()
	return true


func get_action_binding_label(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return "UNBOUND"
	var parts: Array[String] = []
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var k := ev as InputEventKey
			var code: Key = k.keycode if k.keycode != KEY_NONE else k.physical_keycode
			if code != KEY_NONE:
				parts.append(OS.get_keycode_string(code))
		elif ev is InputEventJoypadButton:
			var jb := ev as InputEventJoypadButton
			var meta := get_gamepad_button_meta(int(jb.button_index))
			parts.append(str(meta.get("label", "PAD %d" % int(jb.button_index))))
		elif ev is InputEventJoypadMotion:
			var jm := ev as InputEventJoypadMotion
			if jm.axis == JOY_AXIS_TRIGGER_LEFT:
				parts.append("LT")
			elif jm.axis == JOY_AXIS_TRIGGER_RIGHT:
				parts.append("RT")
			else:
				parts.append("LS")
	return " / ".join(parts) if not parts.is_empty() else "UNBOUND"


func _serialize_input_event(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code: int = int(k.keycode) if k.keycode != KEY_NONE else int(k.physical_keycode)
		if code == 0:
			return {}
		return {
			"type": "key",
			"keycode": code,
			"physical_keycode": int(k.physical_keycode),
		}
	if ev is InputEventJoypadButton:
		var jb := ev as InputEventJoypadButton
		return {
			"type": "joy_button",
			"button_index": int(jb.button_index),
		}
	if ev is InputEventJoypadMotion:
		var jm := ev as InputEventJoypadMotion
		return {
			"type": "joy_axis",
			"axis": int(jm.axis),
			"axis_value": float(jm.axis_value),
		}
	return {}


func _deserialize_input_event(spec: Variant) -> InputEvent:
	if not (spec is Dictionary):
		return null
	var d: Dictionary = spec as Dictionary
	var ev_type := str(d.get("type", "")).strip_edges().to_lower()
	if ev_type == "key":
		var code: int = int(d.get("keycode", 0))
		var phys: int = int(d.get("physical_keycode", 0))
		if code == 0 and phys == 0:
			return null
		var k := InputEventKey.new()
		if code != 0:
			k.keycode = code as Key
		if phys != 0:
			k.physical_keycode = phys as Key
		return k
	if ev_type == "joy_button":
		var jb := InputEventJoypadButton.new()
		jb.device = -1
		jb.button_index = int(d.get("button_index", 0)) as JoyButton
		return jb
	if ev_type == "joy_axis":
		var jm := InputEventJoypadMotion.new()
		jm.device = -1
		jm.axis = int(d.get("axis", 0)) as JoyAxis
		jm.axis_value = float(d.get("axis_value", 1.0))
		return jm
	return null


func _apply_specs_to_action(action: String, specs: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	for raw_spec in specs:
		var ev := _deserialize_input_event(raw_spec)
		if ev != null:
			InputMap.action_add_event(action, ev)


func _specs_match_single_key(specs: Array, expected_keycode: int) -> bool:
	var key_codes: Array[int] = []
	for raw_spec in specs:
		if raw_spec is Dictionary and str((raw_spec as Dictionary).get("type", "")).to_lower() == "key":
			var kc := int((raw_spec as Dictionary).get("keycode", 0))
			if kc != 0:
				key_codes.append(kc)
	return key_codes.size() == 1 and key_codes[0] == expected_keycode


# ==============================================================================
# ConfigFile Atomic Load / Save (user://trainer_settings.cfg)
# ==============================================================================

func save_settings(path: String = SETTINGS_PATH) -> bool:
	var cfg := ConfigFile.new()

	# [audio]
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "cries_volume", cries_volume)

	# [gameplay]
	cfg.set_value("gameplay", "text_speed", text_speed)
	cfg.set_value("gameplay", "screen_shake_enabled", screen_shake_enabled)
	cfg.set_value("gameplay", "auto_save_enabled", auto_save_enabled)
	cfg.set_value("gameplay", "nickname_prompt_enabled", nickname_prompt_enabled)
	cfg.set_value("gameplay", "send_to_amberbox_mode", send_to_amberbox_mode)
	cfg.set_value("gameplay", "follow_partner_enabled", follow_partner_enabled)
	cfg.set_value("gameplay", "exp_share_enabled", exp_share_enabled)
	cfg.set_value("gameplay", "auto_run_enabled", auto_run_enabled)
	cfg.set_value("gameplay", "difficulty_mode", difficulty_mode)
	cfg.set_value("gameplay", "soft_level_caps_enabled", soft_level_caps_enabled)
	cfg.set_value("gameplay", "minimal_grinding_enabled", minimal_grinding_enabled)
	cfg.set_value("gameplay", "battle_tutorial_prompts", battle_tutorial_prompts)
	cfg.set_value("gameplay", "game_speed_multiplier", game_speed_multiplier)
	cfg.set_value("gameplay", "instant_text_enabled", instant_text_enabled)

	# [battle]
	cfg.set_value("battle", "dont_queue_presses", dont_queue_presses)
	cfg.set_value("battle", "auto_attacks_enabled", auto_attacks_enabled)
	cfg.set_value("battle", "auto_guard_enabled", auto_guard_enabled)
	cfg.set_value("battle", "start_in_manual", start_in_manual)
	cfg.set_value("battle", "battle_camera_mode", battle_camera_mode)
	cfg.set_value("battle", "calm_camera", calm_camera)
	cfg.set_value("battle", "battle_animations_enabled", battle_animations_enabled)
	cfg.set_value("battle", "battle_style", battle_style)

	# [display]
	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "vsync_enabled", vsync_enabled)
	cfg.set_value("display", "show_control_bar", show_control_bar)
	if not active_player_style.is_empty():
		cfg.set_value("profile", "active_player_style", active_player_style)

	# [controls]
	cfg.set_value("controls", "_schema_version", 3)
	cfg.set_value("controls", "preset", control_preset)
	for action in REBINDABLE_ACTIONS:
		var serialized: Array = []
		if InputMap.has_action(action):
			for ev in InputMap.action_get_events(action):
				var entry := _serialize_input_event(ev)
				if not entry.is_empty():
					serialized.append(entry)
		cfg.set_value("controls", action, serialized)

	# Atomic write: save to .tmp then rename to target
	var tmp_path := path + ".tmp"
	var save_err := cfg.save(tmp_path)
	if save_err != OK:
		push_warning("TrainerSettings: failed to write temp settings file '%s' (err %d)" % [tmp_path, save_err])
		return false

	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(path)
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if rename_err != OK:
		# Fallback if target existed on a filesystem without replace-on-rename
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(abs_dst)
		rename_err = DirAccess.rename_absolute(abs_tmp, abs_dst)
		if rename_err != OK:
			push_warning("TrainerSettings: atomic rename failed '%s' -> '%s' (err %d)" % [tmp_path, path, rename_err])
			return false

	settings_saved.emit(path)
	return true


func load_settings(path: String = SETTINGS_PATH) -> bool:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return false

	# [audio]
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 0.85)), 0.0, 1.0)
	bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", 0.75)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.90)), 0.0, 1.0)
	cries_volume = clampf(float(cfg.get_value("audio", "cries_volume", 0.90)), 0.0, 1.0)

	# [gameplay]
	var loaded_speed := str(cfg.get_value("gameplay", "text_speed", "normal")).strip_edges().to_lower()
	text_speed = loaded_speed if VALID_TEXT_SPEEDS.has(loaded_speed) else "normal"
	screen_shake_enabled = bool(cfg.get_value("gameplay", "screen_shake_enabled", true))
	auto_save_enabled = bool(cfg.get_value("gameplay", "auto_save_enabled", true))
	nickname_prompt_enabled = bool(cfg.get_value("gameplay", "nickname_prompt_enabled", true))
	var loaded_box := str(cfg.get_value("gameplay", "send_to_amberbox_mode", "manual")).strip_edges().to_lower()
	send_to_amberbox_mode = "automatic" if loaded_box == "automatic" else "manual"
	follow_partner_enabled = bool(cfg.get_value("gameplay", "follow_partner_enabled", true))
	exp_share_enabled = bool(cfg.get_value("gameplay", "exp_share_enabled", true))
	auto_run_enabled = bool(cfg.get_value("gameplay", "auto_run_enabled", false))
	var loaded_diff := str(cfg.get_value("gameplay", "difficulty_mode", "STANDARD")).strip_edges().to_upper()
	difficulty_mode = DifficultyManager.sanitize_difficulty(loaded_diff)
	soft_level_caps_enabled = bool(cfg.get_value("gameplay", "soft_level_caps_enabled", false))
	minimal_grinding_enabled = bool(cfg.get_value("gameplay", "minimal_grinding_enabled", false))
	battle_tutorial_prompts = bool(cfg.get_value("gameplay", "battle_tutorial_prompts", true))
	var loaded_mult: float = float(cfg.get_value("gameplay", "game_speed_multiplier", 1.0))
	game_speed_multiplier = 2.0 if loaded_mult >= 1.5 else 1.0
	instant_text_enabled = bool(cfg.get_value("gameplay", "instant_text_enabled", false))

	# [battle]
	dont_queue_presses = bool(cfg.get_value("battle", "dont_queue_presses", false))
	auto_attacks_enabled = bool(cfg.get_value("battle", "auto_attacks_enabled", false))
	auto_guard_enabled = bool(cfg.get_value("battle", "auto_guard_enabled", false))
	start_in_manual = bool(cfg.get_value("battle", "start_in_manual", true))
	var loaded_cam := str(cfg.get_value("battle", "battle_camera_mode", "side")).strip_edges().to_lower()
	battle_camera_mode = "behind" if loaded_cam == "behind" else "side"
	calm_camera = bool(cfg.get_value("battle", "calm_camera", false))
	battle_animations_enabled = bool(cfg.get_value("battle", "battle_animations_enabled", true))
	var loaded_bs := str(cfg.get_value("battle", "battle_style", "realtime")).strip_edges().to_lower()
	battle_style = "turn_based" if loaded_bs in ["turn_based", "classic", "turn", "tb"] else "realtime"

	# [display]
	var loaded_wm := str(cfg.get_value("display", "window_mode", "windowed")).strip_edges().to_lower()
	window_mode = loaded_wm if VALID_WINDOW_MODES.has(loaded_wm) else "windowed"
	vsync_enabled = bool(cfg.get_value("display", "vsync_enabled", true))
	show_control_bar = bool(cfg.get_value("display", "show_control_bar", true))
	active_player_style = str(cfg.get_value("profile", "active_player_style", "")).strip_edges().to_lower()

	# [controls]
	var ctrl_schema_ver := int(cfg.get_value("controls", "_schema_version", 1))
	control_preset = sanitize_control_preset(str(cfg.get_value("controls", "preset", PRESET_STANDARD)))
	var preset_defaults := get_preset_control_specs(control_preset)
	for action in REBINDABLE_ACTIONS:
		var raw_specs: Variant = cfg.get_value("controls", action, []) if cfg.has_section_key("controls", action) else []
		if raw_specs is Array and not (raw_specs as Array).is_empty():
			# Auto-migrate untouched legacy v1 defaults (Shift Dodge / G Guard) to PB Ranked v2 defaults (Space Dodge / Shift+G Guard)
			if ctrl_schema_ver < 2 and action == "dodge" and _specs_match_single_key(raw_specs as Array, KEY_SHIFT):
				_apply_specs_to_action(action, preset_defaults.get(action, _default_control_specs.get(action, [])) as Array)
			elif ctrl_schema_ver < 2 and action == "guard" and _specs_match_single_key(raw_specs as Array, KEY_G):
				_apply_specs_to_action(action, preset_defaults.get(action, _default_control_specs.get(action, [])) as Array)
			else:
				_apply_specs_to_action(action, raw_specs as Array)
		else:
			_apply_specs_to_action(action, preset_defaults.get(action, _default_control_specs.get(action, [])) as Array)

	apply_audio_settings()
	apply_display_settings()
	apply_base_time_scale()
	settings_loaded.emit()
	settings_changed.emit()
	return true
