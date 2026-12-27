extends CanvasLayer

## Live In-Game Bug Reporter Chat + Screenshot & Video Recorder (res://autoload/bug_reporter.gd).
##
## Always-available HD-2D Carved-Basalt & Aged-Bronze overlay (layer 128, PROCESS_MODE_ALWAYS):
##   - [F9] : Open / Close Live Bug Reporter Chat Drawer (pauses gameplay cleanly while typing)
##   - [F8] : Instant Unobstructed Screenshot (auto-attaches thumbnail preview)
##   - [F7] : Start / Stop Live Video Clip Recorder (6 FPS up to 20s, pulsing ● REC badge)
##
## On Send:
##   1. Captures rich live telemetry JSON (scene, zone, coords, party, battle state, difficulty, preset, FPS)
##   2. Saves screenshot.png and/or video frames + native GDScript video_storyboard.png contact sheet
##      + async H.264 recording.mp4 (auto-detects ffmpeg on PATH or WinGet install)
##   3. Writes to workspace bug_reports/report_<timestamp>/ (with user://bug_reports/ fallback),
##      updates bug_reports/LATEST_REPORT.json & bug_reports/INBOX.md
##   4. Copies a ready-to-paste Antigravity bug-analysis prompt directly to clipboard!

signal reporter_toggled(is_open: bool)
signal screenshot_captured(image: Image)
signal video_recording_changed(is_recording: bool)
signal report_submitted(report_data: Dictionary)

const CATEGORIES: PackedStringArray = ["BUG", "VISUAL", "BALANCE", "UI", "CONTROLS", "AUDIO", "SOFTLOCK"]
const MAX_VIDEO_DURATION_SEC: float = 20.0
const VIDEO_CAPTURE_FPS: float = 6.0
const VIDEO_CAPTURE_INTERVAL: float = 1.0 / VIDEO_CAPTURE_FPS
const VIDEO_MAX_FRAMES: int = 120
const VIDEO_FRAME_WIDTH: int = 576
const VIDEO_FRAME_HEIGHT: int = 360

const COL_BASALT_BG: Color = Color(0.068, 0.076, 0.106, 0.96)
const COL_TRAY_BG: Color = Color(0.095, 0.106, 0.145, 0.96)
const COL_BRONZE: Color = Color("#9B6F3E")
const COL_AMBER: Color = Color("#F4A236")
const COL_GOLD_TEXT: Color = Color("#FFE49B")
const COL_CREAM: Color = Color("#F2EBD9")
const COL_MUTED: Color = Color("#B5AA96")
const COL_CRIMSON: Color = Color("#E84A42")
const COL_EMERALD: Color = Color("#62E694")

var _is_open: bool = false
var _paused_before_open: bool = false
var _selected_category: String = "BUG"
var _auto_snap_enabled: bool = true

var _pending_screenshot: Image = null
var _is_recording: bool = false
var _rec_elapsed_sec: float = 0.0
var _rec_accum_sec: float = 0.0
var _rec_frames: Array[Image] = []
var _rec_capture_busy: bool = false
var _snap_capture_busy: bool = false
var _rec_blink_t: float = 0.0

var _session_reports: Array[Dictionary] = []
var _last_report_dir: String = ""
var _last_clipboard_prompt: String = ""

# UI Nodes
var _root: Control = null
var _dim_bg: ColorRect = null
var _drawer_panel: PanelContainer = null
var _cat_buttons: Dictionary = {} # String -> Button
var _telemetry_lbl: Label = null
var _chat_scroll: ScrollContainer = null
var _chat_feed: VBoxContainer = null
var _thumb_rect: TextureRect = null
var _media_status_lbl: Label = null
var _snap_btn: Button = null
var _rec_btn: Button = null
var _clear_media_btn: Button = null
var _auto_snap_btn: Button = null
var _input_edit: LineEdit = null
var _send_btn: Button = null
var _copy_btn: Button = null
var _folder_btn: Button = null
var _status_lbl: Label = null

# Floating live recording pill & brief shutter toast (visible even while drawer is closed!)
var _rec_pill: PanelContainer = null
var _rec_dot: ColorRect = null
var _rec_pill_lbl: Label = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _toast_tween: Tween = null


func _ready() -> void:
	name = "BugReporter"
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_set_drawer_visible(false, false)


func _exit_tree() -> void:
	if _is_open and get_tree() != null:
		get_tree().paused = _paused_before_open
		_is_open = false


func is_open() -> bool:
	return _is_open


func is_recording() -> bool:
	return _is_recording


func get_last_report_dir() -> String:
	return _last_report_dir


func get_last_clipboard_prompt() -> String:
	return _last_clipboard_prompt


func get_session_report_count() -> int:
	return _session_reports.size()


func get_pending_frame_count() -> int:
	return _rec_frames.size()


func has_pending_screenshot() -> bool:
	return _pending_screenshot != null and not _pending_screenshot.is_empty()


func open_reporter() -> void:
	if _is_open:
		return
	if _is_recording:
		stop_video_recording(false)
	_hide_toast_immediately()
	_set_drawer_visible(true, true)


func close_reporter() -> void:
	if not _is_open:
		return
	_set_drawer_visible(false, true)


func toggle_reporter() -> void:
	if _is_open:
		close_reporter()
	else:
		open_reporter()


func _set_drawer_visible(show_drawer: bool, manage_pause: bool) -> void:
	_is_open = show_drawer
	if is_instance_valid(_dim_bg):
		_dim_bg.visible = show_drawer
	if is_instance_valid(_drawer_panel):
		_drawer_panel.visible = show_drawer

	if manage_pause and get_tree() != null:
		if show_drawer:
			_paused_before_open = get_tree().paused
			get_tree().paused = true
		else:
			get_tree().paused = _paused_before_open

	if show_drawer:
		_refresh_telemetry_strip()
		_refresh_media_strip()
		_refresh_category_buttons()
		if is_instance_valid(_input_edit):
			_input_edit.call_deferred("grab_focus")
			_input_edit.call_deferred("select_all")
		if AudioManager != null and AudioManager.has_method("play_ui_sfx"):
			AudioManager.play_ui_sfx("menu_open")
	elif manage_pause:
		if is_instance_valid(_input_edit):
			_input_edit.release_focus()
		if AudioManager != null and AudioManager.has_method("play_ui_sfx"):
			AudioManager.play_ui_sfx("menu_close")
	reporter_toggled.emit(_is_open)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_F9:
				get_viewport().set_input_as_handled()
				toggle_reporter()
				return
			elif k.keycode == KEY_F8:
				get_viewport().set_input_as_handled()
				capture_screenshot_async()
				return
			elif k.keycode == KEY_F7:
				get_viewport().set_input_as_handled()
				toggle_video_recording()
				return

			if _is_open:
				if k.keycode == KEY_ESCAPE:
					get_viewport().set_input_as_handled()
					close_reporter()
					return
				if (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER) and k.ctrl_pressed:
					get_viewport().set_input_as_handled()
					submit_current_report()
					return
				# Consume non-LineEdit gameplay keys while chat drawer is open so typing NEVER leaks into gameplay!
				if is_instance_valid(_input_edit) and not _input_edit.has_focus():
					get_viewport().set_input_as_handled()
					return


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	# Block any residual keyboard/gamepad events from reaching OverworldPlayer / PauseMenu / BattleArena
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _is_recording:
		_rec_elapsed_sec += delta
		_rec_accum_sec += delta
		_rec_blink_t += delta
		_update_rec_pill()
		if _rec_accum_sec >= VIDEO_CAPTURE_INTERVAL and not _rec_capture_busy:
			_rec_accum_sec = 0.0
			_capture_video_frame_async()
		if _rec_elapsed_sec >= MAX_VIDEO_DURATION_SEC or _rec_frames.size() >= VIDEO_MAX_FRAMES:
			stop_video_recording(true)


# ==============================================================================
# Screenshot & Live Video Recording
# ==============================================================================

func capture_screenshot_async() -> void:
	if _snap_capture_busy:
		return
	_snap_capture_busy = true
	var was_open := _is_open
	if was_open:
		if is_instance_valid(_dim_bg):
			_dim_bg.visible = false
		if is_instance_valid(_drawer_panel):
			_drawer_panel.visible = false
	if is_instance_valid(_toast_panel):
		_toast_panel.visible = false

	var img := await _grab_clean_viewport_image(false)

	if was_open:
		if is_instance_valid(_dim_bg):
			_dim_bg.visible = true
		if is_instance_valid(_drawer_panel):
			_drawer_panel.visible = true
	_snap_capture_busy = false

	if img != null and not img.is_empty():
		_pending_screenshot = img
		_refresh_media_strip()
		screenshot_captured.emit(img)
		if was_open:
			_set_status("Screenshot captured (%dx%d) — ready to send!" % [img.get_width(), img.get_height()], COL_EMERALD)
		else:
			_show_toast("SCREENSHOT ATTACHED! Press [F9] to add note & send", COL_EMERALD)
		if AudioManager != null and AudioManager.has_method("play_sfx"):
			AudioManager.play_sfx("ui_confirm", 0.12, -4.0)
	else:
		_set_status("Screenshot unavailable in headless mode (telemetry still works).", COL_AMBER)


func toggle_video_recording() -> void:
	if _is_recording:
		stop_video_recording(true)
	else:
		start_video_recording()


func start_video_recording() -> void:
	if _is_recording:
		return
	_rec_frames.clear()
	_rec_elapsed_sec = 0.0
	_rec_accum_sec = VIDEO_CAPTURE_INTERVAL # Grab frame #1 right away
	_rec_blink_t = 0.0
	_is_recording = true
	if _is_open:
		# Collapse drawer & unpause so player can reproduce the bug live while recording!
		_set_drawer_visible(false, true)
	_update_rec_pill()
	if is_instance_valid(_rec_pill):
		_rec_pill.visible = true
	_show_toast("RECORDING LIVE CLIP... Press [F7] when done (max 20s)", COL_CRIMSON)
	video_recording_changed.emit(true)


func stop_video_recording(reopen_drawer: bool = true) -> void:
	if not _is_recording:
		return
	_is_recording = false
	_hide_toast_immediately()
	if is_instance_valid(_rec_pill):
		_rec_pill.visible = false
	video_recording_changed.emit(false)
	_refresh_media_strip()
	if reopen_drawer:
		_set_drawer_visible(true, true)
		_set_status("Recorded %.1fs (%d frames) — describe the bug & press SEND!" % [_rec_elapsed_sec, _rec_frames.size()], COL_EMERALD)
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("ui_confirm", 0.0, -4.0)


func _capture_video_frame_async() -> void:
	if _rec_capture_busy or not _is_recording:
		return
	_rec_capture_busy = true
	var img := await _grab_clean_viewport_image(true)
	_rec_capture_busy = false
	if not _is_recording:
		return
	if img != null and not img.is_empty() and _rec_frames.size() < VIDEO_MAX_FRAMES:
		_rec_frames.append(img)


func _grab_clean_viewport_image(downscale_for_video: bool) -> Image:
	if DisplayServer.get_name() == "headless":
		return _make_headless_placeholder_image(downscale_for_video)
	if get_tree() == null or get_viewport() == null:
		return null
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or get_viewport() == null:
		return null
	var vtex := get_viewport().get_texture()
	if vtex == null:
		return null
	var img := vtex.get_image()
	if img == null or img.is_empty():
		return null
	if downscale_for_video and (img.get_width() > VIDEO_FRAME_WIDTH or img.get_height() > VIDEO_FRAME_HEIGHT):
		img.resize(VIDEO_FRAME_WIDTH, VIDEO_FRAME_HEIGHT, Image.INTERPOLATE_NEAREST)
	return img


func _make_headless_placeholder_image(is_video: bool) -> Image:
	var w := 288 if is_video else 384
	var h := 180 if is_video else 240
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.08, 0.10, 0.15, 1.0))
	for x in range(w):
		img.set_pixel(x, 0, COL_AMBER)
		img.set_pixel(x, h - 1, COL_AMBER)
	for y in range(h):
		img.set_pixel(0, y, COL_AMBER)
		img.set_pixel(w - 1, y, COL_AMBER)
	return img


# ==============================================================================
# Bundle Export: JSON Telemetry + Screenshot + Storyboard PNG + Async MP4
# ==============================================================================

func submit_current_report(message_override: String = "", category_override: String = "") -> Dictionary:
	var msg := message_override.strip_edges()
	if msg.is_empty() and is_instance_valid(_input_edit):
		msg = _input_edit.text.strip_edges()
	if msg.is_empty():
		if has_pending_screenshot() or not _rec_frames.is_empty():
			msg = "Attached live capture for inspection."
		else:
			_set_status("Type a quick bug note first (or press F8 Snap / F7 Rec)!", COL_AMBER)
			return {}

	var cat := category_override.strip_edges().to_upper()
	if cat.is_empty() or not CATEGORIES.has(cat):
		cat = _selected_category

	# Auto-capture a fresh unobstructed screenshot if nothing is attached yet & auto-snap is ON
	if _auto_snap_enabled and not has_pending_screenshot() and _rec_frames.is_empty():
		await capture_screenshot_async()

	var report_bundle := _write_report_bundle(msg, cat)
	if report_bundle.is_empty():
		_set_status("Could not save bug report folder — check write permissions.", COL_CRIMSON)
		return {}

	_session_reports.append(report_bundle)
	_append_chat_bubble(report_bundle)

	# Clear message box & consumed attachments for the next quick report
	if is_instance_valid(_input_edit):
		_input_edit.text = ""
	_pending_screenshot = null
	_rec_frames.clear()
	_rec_elapsed_sec = 0.0
	_refresh_media_strip()

	var prompt_txt := str(report_bundle.get("clipboard_prompt", ""))
	_last_clipboard_prompt = prompt_txt
	if DisplayServer.get_name() != "headless" and not prompt_txt.is_empty():
		DisplayServer.clipboard_set(prompt_txt)

	var video_note := ""
	if bool(report_bundle.get("has_video", false)):
		video_note = " + MP4 & storyboard"
	elif bool(report_bundle.get("has_screenshot", false)):
		video_note = " + screenshot"
	_set_status("SAVED%s & COPIED TO CLIPBOARD! Paste right into chat." % video_note, COL_EMERALD)
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("ui_confirm", 0.06, -3.0)
	report_submitted.emit(report_bundle)
	return report_bundle


func _resolve_reports_root_dir() -> String:
	# Prefer the workspace project bug_reports/ folder on the developer's PC so Antigravity can read it directly!
	var candidates: Array[String] = []
	var proj_dir := ProjectSettings.globalize_path("res://").simplify_path()
	if not proj_dir.is_empty() and DirAccess.dir_exists_absolute(proj_dir) and FileAccess.file_exists(proj_dir.path_join("project.godot")):
		candidates.append(proj_dir.path_join("bug_reports"))
	var exe_dir := OS.get_executable_path().get_base_dir()
	if not exe_dir.is_empty():
		var p1 := exe_dir.path_join("..\\..\\amber_epoch_bw2_godot")
		if DirAccess.dir_exists_absolute(p1):
			candidates.append(p1.simplify_path().path_join("bug_reports"))
		var p2 := exe_dir.path_join("..\\amber_epoch_bw2_godot")
		if DirAccess.dir_exists_absolute(p2):
			candidates.append(p2.simplify_path().path_join("bug_reports"))
	if DirAccess.dir_exists_absolute("D:/Amber Epoch/amber_epoch_bw2_godot"):
		candidates.append("D:/Amber Epoch/amber_epoch_bw2_godot/bug_reports")
	candidates.append(ProjectSettings.globalize_path("user://bug_reports").simplify_path())

	for cand in candidates:
		var clean := cand.replace("\\", "/")
		var mk_err := DirAccess.make_dir_recursive_absolute(clean)
		if mk_err == OK or DirAccess.dir_exists_absolute(clean):
			return clean
	return ProjectSettings.globalize_path("user://bug_reports").replace("\\", "/")


func _collect_live_telemetry() -> Dictionary:
	var scene_path := ""
	var zone_id := ""
	var habitat_id := ""
	var player_pos := [0.0, 0.0]
	var in_battle := false
	var battle_info: Dictionary = {}

	if get_tree() != null and get_tree().current_scene != null:
		var cs := get_tree().current_scene
		scene_path = str(cs.scene_file_path)
		if scene_path.is_empty():
			scene_path = cs.name
		if "zone_id" in cs:
			zone_id = str(cs.get("zone_id"))
		if "habitat_id" in cs:
			habitat_id = str(cs.get("habitat_id"))
		var pl := get_tree().get_first_node_in_group("player")
		if is_instance_valid(pl) and pl is Node2D:
			var p2 := (pl as Node2D).global_position
			player_pos = [snappedf(p2.x, 0.1), snappedf(p2.y, 0.1)]
		if cs.name.to_lower().contains("battle") or ("pb_engine" in cs):
			in_battle = true
			var eb: Variant = cs.get("enemy_battler")
			if eb != null and is_instance_valid(eb):
				battle_info["enemy_species"] = str(eb.get("species_id"))
				battle_info["enemy_name"] = str(eb.get("display_name"))
				battle_info["enemy_level"] = int(eb.get("level"))
				battle_info["enemy_hp"] = "%d/%d" % [int(eb.get("hp")), int(eb.get("max_hp"))]
			var eng: Variant = cs.get("pb_engine")
			if eng != null and is_instance_valid(eng):
				battle_info["control_mode"] = "MANUAL" if int(eng.get("control_mode")) == 1 else "AUTO"

	var party_summary: Array[Dictionary] = []
	var story_act := 1
	var cleared_trials: Array[String] = []
	var diff_mode := "STANDARD"
	var game_mode := "CLASSIC"
	var min_grind := false
	var soft_caps := false
	var ext_mode := false
	if GameState != null:
		if zone_id.is_empty():
			zone_id = str(GameState.current_zone_id)
		if habitat_id.is_empty():
			habitat_id = str(GameState.current_habitat_id)
		story_act = GameState.get_current_story_act() if GameState.has_method("get_current_story_act") else 1
		for tid in GameState.cleared_apex_trials:
			cleared_trials.append(str(tid))
		diff_mode = DifficultyManager.get_difficulty_mode()
		min_grind = DifficultyManager.is_minimal_grinding_enabled()
		soft_caps = DifficultyManager.is_soft_level_cap_enabled()
		ext_mode = bool(GameState.is_extinction_mode)
		if GameState.game_mode_config is Dictionary:
			game_mode = str((GameState.game_mode_config as Dictionary).get("mode", "CLASSIC"))
		for mon in GameState.party:
			if mon is Dictionary:
				var md := mon as Dictionary
				party_summary.append({
					"species_id": str(md.get("species_id", "")),
					"level": int(md.get("level", 1)),
					"hp": "%d/%d" % [int(md.get("hp", 0)), int(md.get("max_hp", 1))],
					"ability": str(md.get("ability", "")),
					"held_item": str(md.get("held_item", "")),
					"moves": md.get("moves", []),
				})

	var preset := "standard"
	if TrainerSettings != null and "control_preset" in TrainerSettings:
		preset = str(TrainerSettings.get("control_preset"))

	return {
		"scene_path": scene_path,
		"zone_id": zone_id,
		"habitat_id": habitat_id,
		"player_pos": player_pos,
		"story_act": story_act,
		"cleared_trials_count": cleared_trials.size(),
		"cleared_trials": cleared_trials,
		"game_mode": game_mode,
		"difficulty_mode": diff_mode,
		"minimal_grinding": min_grind,
		"soft_level_caps": soft_caps,
		"extinction_mode": ext_mode,
		"control_preset": preset,
		"in_battle": in_battle,
		"battle": battle_info,
		"party": party_summary,
		"fps": int(Engine.get_frames_per_second()),
		"window_size": [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y] if DisplayServer.get_name() != "headless" else [1152, 720],
	}


func _write_report_bundle(message: String, category: String) -> Dictionary:
	var root_dir := _resolve_reports_root_dir()
	var dt := Time.get_datetime_dict_from_system()
	var stamp := "%04d%02d%02d_%02d%02d%02d_%03d" % [
		int(dt["year"]), int(dt["month"]), int(dt["day"]),
		int(dt["hour"]), int(dt["minute"]), int(dt["second"]),
		Time.get_ticks_msec() % 1000,
	]
	var report_id := "report_%s" % stamp
	var report_dir := root_dir.path_join(report_id).replace("\\", "/")
	var mk := DirAccess.make_dir_recursive_absolute(report_dir)
	if mk != OK and not DirAccess.dir_exists_absolute(report_dir):
		return {}

	var telemetry := _collect_live_telemetry()
	var screenshot_path := ""
	var storyboard_path := ""
	var mp4_path := ""
	var frames_dir := ""
	var frame_count := 0
	var ffmpeg_spawned := false

	# 1. Save Screenshot PNG (if captured)
	if has_pending_screenshot():
		screenshot_path = report_dir.path_join("screenshot.png")
		_pending_screenshot.save_png(screenshot_path)

	# 2. Save Video Frames + Native Storyboard Contact Sheet + Async FFmpeg MP4 (if recorded)
	if not _rec_frames.is_empty():
		frame_count = _rec_frames.size()
		frames_dir = report_dir.path_join("frames")
		DirAccess.make_dir_recursive_absolute(frames_dir)
		for i in range(frame_count):
			var fp := frames_dir.path_join("frame_%04d.png" % (i + 1))
			_rec_frames[i].save_png(fp)
		# Also save first frame as screenshot.png if user didn't take a separate snap
		if screenshot_path.is_empty():
			screenshot_path = report_dir.path_join("screenshot.png")
			_rec_frames[0].save_png(screenshot_path)
		# Build native GDScript 4x3 contact sheet storyboard (always readable immediately!)
		var board_img := _build_video_storyboard(_rec_frames)
		if board_img != null:
			storyboard_path = report_dir.path_join("video_storyboard.png")
			board_img.save_png(storyboard_path)
		# Spawn non-blocking ffmpeg H.264 MP4 encode if ffmpeg is available
		mp4_path = report_dir.path_join("recording.mp4")
		ffmpeg_spawned = _spawn_ffmpeg_mp4_encode(frames_dir, mp4_path)

	# 3. Build ready-to-paste Antigravity prompt
	var lead_str := "No Party"
	var p_arr: Array = telemetry.get("party", []) as Array
	if not p_arr.is_empty() and p_arr[0] is Dictionary:
		var lm := p_arr[0] as Dictionary
		lead_str = "%s Lv.%d (%s HP)" % [str(lm.get("species_id", "?")).capitalize(), int(lm.get("level", 1)), str(lm.get("hp", "?"))]

	var prompt_parts: PackedStringArray = [
		"[AMBER EPOCH BUG REPORT · %s]" % category,
		"Note: \"%s\"" % message,
		"Location: %s (%s) pos=%s" % [str(telemetry.get("zone_id", "")), str(telemetry.get("scene_path", "")), str(telemetry.get("player_pos", []))],
		"State: %s | Difficulty=%s | Preset=%s | Lead=%s" % [
			str(telemetry.get("game_mode", "CLASSIC")),
			str(telemetry.get("difficulty_mode", "STANDARD")),
			str(telemetry.get("control_preset", "standard")),
			lead_str,
		],
		"Report JSON: %s" % report_dir.path_join("report.json"),
	]
	if not screenshot_path.is_empty():
		prompt_parts.append("Screenshot: %s" % screenshot_path)
	if not storyboard_path.is_empty():
		prompt_parts.append("Video Storyboard (%d frames, %.1fs): %s" % [frame_count, _rec_elapsed_sec, storyboard_path])
	if ffmpeg_spawned and not mp4_path.is_empty():
		prompt_parts.append("Video MP4: %s" % mp4_path)
	var clipboard_prompt := "\n".join(prompt_parts)

	var payload: Dictionary = {
		"report_id": report_id,
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"category": category,
		"message": message,
		"report_dir": report_dir,
		"has_screenshot": not screenshot_path.is_empty(),
		"screenshot_path": screenshot_path,
		"has_video": frame_count > 0,
		"video_duration_sec": snappedf(_rec_elapsed_sec, 0.1),
		"video_frame_count": frame_count,
		"video_storyboard_path": storyboard_path,
		"video_mp4_path": mp4_path if ffmpeg_spawned else "",
		"ffmpeg_encoding": ffmpeg_spawned,
		"telemetry": telemetry,
		"clipboard_prompt": clipboard_prompt,
	}

	var json_str := JSON.stringify(payload, "\t")
	var jf := FileAccess.open(report_dir.path_join("report.json"), FileAccess.WRITE)
	if jf != null:
		jf.store_string(json_str)
		jf.close()

	# Update LATEST_REPORT.json so Antigravity can jump straight to the newest bug report
	var lf := FileAccess.open(root_dir.path_join("LATEST_REPORT.json"), FileAccess.WRITE)
	if lf != null:
		lf.store_string(json_str)
		lf.close()

	# Append human-readable entry to bug_reports/INBOX.md
	var inbox_path := root_dir.path_join("INBOX.md")
	var existing_inbox := ""
	if FileAccess.file_exists(inbox_path):
		existing_inbox = FileAccess.get_file_as_string(inbox_path)
	else:
		existing_inbox = "# Amber Epoch — Live In-Game Bug Reports\n\n"
	var md_entry := "## [%s] %s (%s)\n- **Note:** %s\n- **Zone:** `%s` (`%s`) @ `%s`\n- **Mode:** `%s` / `%s` / Preset `%s` | **Lead:** %s\n- **Report:** `%s`\n" % [
		category,
		report_id,
		str(payload["timestamp"]),
		message,
		str(telemetry.get("zone_id", "")),
		str(telemetry.get("scene_path", "")),
		str(telemetry.get("player_pos", [])),
		str(telemetry.get("game_mode", "CLASSIC")),
		str(telemetry.get("difficulty_mode", "STANDARD")),
		str(telemetry.get("control_preset", "standard")),
		lead_str,
		report_dir.path_join("report.json"),
	]
	if not screenshot_path.is_empty():
		md_entry += "- **Screenshot:** `%s`\n" % screenshot_path
	if not storyboard_path.is_empty():
		md_entry += "- **Video Storyboard:** `%s` (%d frames / %.1fs)\n" % [storyboard_path, frame_count, _rec_elapsed_sec]
	if ffmpeg_spawned and not mp4_path.is_empty():
		md_entry += "- **Video MP4:** `%s`\n" % mp4_path
	md_entry += "\n"
	var inf := FileAccess.open(inbox_path, FileAccess.WRITE)
	if inf != null:
		inf.store_string(existing_inbox + md_entry)
		inf.close()

	_last_report_dir = report_dir
	return payload


func _build_video_storyboard(frames: Array[Image]) -> Image:
	if frames.is_empty():
		return null
	var cols: int = 4
	var max_tiles: int = mini(12, frames.size())
	var rows: int = int(ceil(float(max_tiles) / float(cols)))
	var tile_w: int = 288
	var tile_h: int = 180
	var pad: int = 4
	var out_w: int = cols * tile_w + (cols + 1) * pad
	var out_h: int = rows * tile_h + (rows + 1) * pad
	var sheet := Image.create(out_w, out_h, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.055, 0.062, 0.086, 1.0))

	for idx in range(max_tiles):
		var src_i := 0 if max_tiles == 1 else int(round(float(idx) * float(frames.size() - 1) / float(max_tiles - 1)))
		var src := frames[clampi(src_i, 0, frames.size() - 1)].duplicate() as Image
		if src.get_format() != Image.FORMAT_RGBA8:
			src.convert(Image.FORMAT_RGBA8)
		src.resize(tile_w, tile_h, Image.INTERPOLATE_NEAREST)
		var cx := idx % cols
		var cy := idx / cols
		var dst_x := pad + cx * (tile_w + pad)
		var dst_y := pad + cy * (tile_h + pad)
		# Crisp bronze 1px border around each storyboard keyframe
		for bx in range(dst_x - 1, dst_x + tile_w + 1):
			if bx >= 0 and bx < out_w:
				if dst_y - 1 >= 0:
					sheet.set_pixel(bx, dst_y - 1, COL_BRONZE)
				if dst_y + tile_h < out_h:
					sheet.set_pixel(bx, dst_y + tile_h, COL_BRONZE)
		for by in range(dst_y - 1, dst_y + tile_h + 1):
			if by >= 0 and by < out_h:
				if dst_x - 1 >= 0:
					sheet.set_pixel(dst_x - 1, by, COL_BRONZE)
				if dst_x + tile_w < out_w:
					sheet.set_pixel(dst_x + tile_w, by, COL_BRONZE)
		sheet.blit_rect(src, Rect2i(0, 0, tile_w, tile_h), Vector2i(dst_x, dst_y))
	return sheet


func _find_ffmpeg_executable() -> String:
	var local_app := OS.get_environment("LOCALAPPDATA")
	if not local_app.is_empty():
		var wg_root := local_app.path_join("Microsoft/WinGet/Packages")
		var d := DirAccess.open(wg_root)
		if d != null:
			d.list_dir_begin()
			var entry := d.get_next()
			while not entry.is_empty():
				if d.current_is_dir() and entry.begins_with("Gyan.FFmpeg"):
					var pkg_dir := wg_root.path_join(entry)
					var sub := DirAccess.open(pkg_dir)
					if sub != null:
						sub.list_dir_begin()
						var se := sub.get_next()
						while not se.is_empty():
							var cand := pkg_dir.path_join(se).path_join("bin/ffmpeg.exe")
							if FileAccess.file_exists(cand):
								return cand
							se = sub.get_next()
				entry = d.get_next()
	return "ffmpeg"


func _spawn_ffmpeg_mp4_encode(frames_dir: String, out_mp4: String) -> bool:
	var ffmpeg_exe := _find_ffmpeg_executable()
	var in_pattern := frames_dir.path_join("frame_%04d.png")
	var args := PackedStringArray([
		"-y",
		"-framerate", str(int(VIDEO_CAPTURE_FPS)),
		"-i", in_pattern,
		"-c:v", "libx264",
		"-pix_fmt", "yuv420p",
		"-movflags", "+faststart",
		out_mp4,
	])
	var pid := OS.create_process(ffmpeg_exe, args, false)
	return pid > 0


# ==============================================================================
# HD-2D Carved-Basalt & Aged-Bronze UI Builder
# ==============================================================================

func _make_box(bg: Color, border: Color, bw: int = 1, pad_h: float = 5.0, pad_v: float = 3.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _make_btn(txt: String, accent: Color = COL_BRONZE, font_sz: int = 5) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var f := MesozoicUIStyle.get_title_font()
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", COL_CREAM)
	b.add_theme_color_override("font_hover_color", COL_GOLD_TEXT)
	b.add_theme_stylebox_override("normal", _make_box(Color("#181C26"), accent, 1, 4.0, 2.0))
	b.add_theme_stylebox_override("hover", _make_box(Color("#26221C"), COL_AMBER, 1, 4.0, 2.0))
	b.add_theme_stylebox_override("pressed", _make_box(Color("#322719"), COL_GOLD_TEXT, 1, 4.0, 2.0))
	return b


func _build_ui() -> void:
	var title_font := MesozoicUIStyle.get_title_font()
	var body_font := MesozoicUIStyle.get_pixel_font()

	_root = Control.new()
	_root.name = "BugReporterRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	# 1. Backdrop Dim (visible only when drawer is open)
	_dim_bg = ColorRect.new()
	_dim_bg.name = "BugReporterDim"
	_dim_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_bg.color = Color(0.02, 0.025, 0.045, 0.56)
	_dim_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim_bg.visible = false
	_root.add_child(_dim_bg)

	# 2. Main Centered Bug Reporter Chat Drawer (348 x 210 inside 384x240 base canvas)
	_drawer_panel = PanelContainer.new()
	_drawer_panel.name = "BugReporterDrawer"
	_drawer_panel.set_anchors_preset(Control.PRESET_CENTER)
	_drawer_panel.offset_left = -174.0
	_drawer_panel.offset_right = 174.0
	_drawer_panel.offset_top = -105.0
	_drawer_panel.offset_bottom = 105.0
	_drawer_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_drawer_panel.add_theme_stylebox_override("panel", _make_box(COL_BASALT_BG, COL_AMBER, 2, 7.0, 5.0))
	_drawer_panel.visible = false
	_root.add_child(_drawer_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	_drawer_panel.add_child(vb)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vb.add_child(hdr)

	var accent_bar := ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(2.0, 10.0)
	accent_bar.color = COL_AMBER
	hdr.add_child(accent_bar)

	var title_lbl := Label.new()
	title_lbl.text = "LIVE BUG REPORTER  [F9]"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_override("font", title_font)
	title_lbl.add_theme_font_size_override("font_size", 7)
	title_lbl.add_theme_color_override("font_color", COL_GOLD_TEXT)
	hdr.add_child(title_lbl)

	_folder_btn = _make_btn("FOLDER", COL_BRONZE, 5)
	_folder_btn.name = "BugReportOpenFolderBtn"
	_folder_btn.pressed.connect(_on_open_folder_pressed)
	hdr.add_child(_folder_btn)

	_copy_btn = _make_btn("COPY", COL_BRONZE, 5)
	_copy_btn.name = "BugReportCopyPromptBtn"
	_copy_btn.pressed.connect(_on_copy_prompt_pressed)
	hdr.add_child(_copy_btn)

	var close_btn := _make_btn("CLOSE [ESC]", COL_CRIMSON, 5)
	close_btn.name = "BugReportCloseBtn"
	close_btn.pressed.connect(close_reporter)
	hdr.add_child(close_btn)

	# Live Telemetry Context Strip
	_telemetry_lbl = Label.new()
	_telemetry_lbl.name = "BugReporterTelemetry"
	_telemetry_lbl.clip_text = true
	_telemetry_lbl.add_theme_font_override("font", body_font)
	_telemetry_lbl.add_theme_font_size_override("font_size", 5)
	_telemetry_lbl.add_theme_color_override("font_color", Color("#9FD8FF"))
	vb.add_child(_telemetry_lbl)

	# Category Pills Row
	var cat_row := HBoxContainer.new()
	cat_row.name = "CategoryPillsRow"
	cat_row.add_theme_constant_override("separation", 2)
	vb.add_child(cat_row)
	_cat_buttons.clear()
	for cat_name in CATEGORIES:
		var cb := _make_btn(cat_name, COL_BRONZE, 5)
		cb.name = "CatBtn_" + cat_name
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_cat := cat_name
		cb.pressed.connect(func() -> void:
			_selected_category = cap_cat
			_refresh_category_buttons()
		)
		cat_row.add_child(cb)
		_cat_buttons[cat_name] = cb

	# Chat History Feed Panel
	var feed_panel := PanelContainer.new()
	feed_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feed_panel.add_theme_stylebox_override("panel", _make_box(COL_TRAY_BG, Color("#5E462A"), 1, 4.0, 3.0))
	vb.add_child(feed_panel)

	_chat_scroll = ScrollContainer.new()
	_chat_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	feed_panel.add_child(_chat_scroll)

	_chat_feed = VBoxContainer.new()
	_chat_feed.name = "BugChatFeed"
	_chat_feed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_feed.add_theme_constant_override("separation", 3)
	_chat_scroll.add_child(_chat_feed)

	var welcome_lbl := Label.new()
	welcome_lbl.text = "Point out any bug in real time! Attach a Screenshot [F8] or Video Clip [F7], type what you saw below, and hit SEND — saves everything to bug_reports/ and copies a ready prompt to your clipboard."
	welcome_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	welcome_lbl.add_theme_font_override("font", body_font)
	welcome_lbl.add_theme_font_size_override("font_size", 5)
	welcome_lbl.add_theme_color_override("font_color", COL_MUTED)
	_chat_feed.add_child(welcome_lbl)

	# Media Capture & Thumbnail Strip
	var media_panel := PanelContainer.new()
	media_panel.add_theme_stylebox_override("panel", _make_box(Color("#12151E"), COL_BRONZE, 1, 4.0, 2.5))
	vb.add_child(media_panel)

	var media_hb := HBoxContainer.new()
	media_hb.add_theme_constant_override("separation", 4)
	media_panel.add_child(media_hb)

	var thumb_frame := PanelContainer.new()
	thumb_frame.custom_minimum_size = Vector2(36.0, 22.0)
	thumb_frame.add_theme_stylebox_override("panel", _make_box(Color("#0A0C12"), Color("#6C5032"), 1, 1.0, 1.0))
	media_hb.add_child(thumb_frame)

	_thumb_rect = TextureRect.new()
	_thumb_rect.name = "MediaPreviewThumb"
	_thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_thumb_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	thumb_frame.add_child(_thumb_rect)

	_media_status_lbl = Label.new()
	_media_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_media_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_media_status_lbl.clip_text = true
	_media_status_lbl.add_theme_font_override("font", body_font)
	_media_status_lbl.add_theme_font_size_override("font_size", 5)
	_media_status_lbl.add_theme_color_override("font_color", COL_CREAM)
	media_hb.add_child(_media_status_lbl)

	_snap_btn = _make_btn("SNAP [F8]", Color("#4CE6FF"), 5)
	_snap_btn.name = "BugReportSnapBtn"
	_snap_btn.pressed.connect(capture_screenshot_async)
	media_hb.add_child(_snap_btn)

	_rec_btn = _make_btn("REC [F7]", COL_CRIMSON, 5)
	_rec_btn.name = "BugReportRecBtn"
	_rec_btn.pressed.connect(toggle_video_recording)
	media_hb.add_child(_rec_btn)

	_auto_snap_btn = _make_btn("AUTO:ON", COL_EMERALD, 5)
	_auto_snap_btn.name = "BugReportAutoSnapBtn"
	_auto_snap_btn.pressed.connect(func() -> void:
		_auto_snap_enabled = not _auto_snap_enabled
		_refresh_media_strip()
	)
	media_hb.add_child(_auto_snap_btn)

	_clear_media_btn = _make_btn("CLR", COL_BRONZE, 5)
	_clear_media_btn.name = "BugReportClearMediaBtn"
	_clear_media_btn.pressed.connect(func() -> void:
		_pending_screenshot = null
		_rec_frames.clear()
		_rec_elapsed_sec = 0.0
		_refresh_media_strip()
		_set_status("Cleared attached media.", COL_MUTED)
	)
	media_hb.add_child(_clear_media_btn)

	# Real-Time Chat Input Row
	var input_hb := HBoxContainer.new()
	input_hb.add_theme_constant_override("separation", 4)
	vb.add_child(input_hb)

	_input_edit = LineEdit.new()
	_input_edit.name = "BugReportChatInput"
	_input_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_edit.custom_minimum_size = Vector2(0.0, 18.0)
	_input_edit.placeholder_text = "Type bug note here & press Enter to send right away..."
	_input_edit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_input_edit.add_theme_font_override("font", body_font)
	_input_edit.add_theme_font_size_override("font_size", 6)
	_input_edit.add_theme_color_override("font_color", Color("#FFF8E8"))
	_input_edit.add_theme_color_override("font_placeholder_color", Color("#8F887A"))
	_input_edit.add_theme_stylebox_override("normal", _make_box(Color("#0E121B"), COL_BRONZE, 1, 5.0, 2.0))
	_input_edit.add_theme_stylebox_override("focus", _make_box(Color("#131926"), COL_AMBER, 1, 5.0, 2.0))
	_input_edit.text_submitted.connect(func(_t: String) -> void: submit_current_report())
	input_hb.add_child(_input_edit)

	_send_btn = _make_btn("SEND REPORT", COL_AMBER, 6)
	_send_btn.name = "BugReportSendBtn"
	_send_btn.custom_minimum_size = Vector2(68.0, 18.0)
	_send_btn.add_theme_stylebox_override("normal", _make_box(Color("#362614"), COL_AMBER, 1, 5.0, 2.0))
	_send_btn.add_theme_color_override("font_color", COL_GOLD_TEXT)
	_send_btn.pressed.connect(func() -> void: submit_current_report())
	input_hb.add_child(_send_btn)

	# Bottom Status Line
	_status_lbl = Label.new()
	_status_lbl.name = "BugReportStatusLabel"
	_status_lbl.text = "Ready · [F8] Screenshot · [F7] Video Clip · [Enter] Save & Copy Prompt"
	_status_lbl.clip_text = true
	_status_lbl.add_theme_font_override("font", body_font)
	_status_lbl.add_theme_font_size_override("font_size", 5)
	_status_lbl.add_theme_color_override("font_color", COL_MUTED)
	vb.add_child(_status_lbl)

	# 3. Unobtrusive Floating Video Recording Pill (top-right, clear of top-left zone banner & toasts!)
	_rec_pill = PanelContainer.new()
	_rec_pill.name = "BugRecorderLivePill"
	_rec_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_rec_pill.offset_left = -132.0
	_rec_pill.offset_right = -6.0
	_rec_pill.offset_top = 6.0
	_rec_pill.offset_bottom = 20.0
	_rec_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_rec_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rec_pill.add_theme_stylebox_override("panel", _make_box(Color(0.20, 0.04, 0.05, 0.94), COL_CRIMSON, 1, 5.0, 2.0))
	_rec_pill.visible = false
	_rec_pill.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			stop_video_recording(true)
	)
	_root.add_child(_rec_pill)

	var r_hb := HBoxContainer.new()
	r_hb.add_theme_constant_override("separation", 4)
	r_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rec_pill.add_child(r_hb)

	_rec_dot = ColorRect.new()
	_rec_dot.custom_minimum_size = Vector2(5.0, 5.0)
	_rec_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rec_dot.color = COL_CRIMSON
	_rec_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_hb.add_child(_rec_dot)

	_rec_pill_lbl = Label.new()
	_rec_pill_lbl.text = "REC 00:00  [F7 STOP]"
	_rec_pill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rec_pill_lbl.add_theme_font_override("font", title_font)
	_rec_pill_lbl.add_theme_font_size_override("font_size", 5)
	_rec_pill_lbl.add_theme_color_override("font_color", Color("#FFD6D4"))
	r_hb.add_child(_rec_pill_lbl)

	# 4. Brief Non-Blocking Capture Toast (bottom-center above control bar, zero top-bar clash!)
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "BugReporterToast"
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -132.0
	_toast_panel.offset_right = 132.0
	_toast_panel.offset_top = -42.0
	_toast_panel.offset_bottom = -26.0
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toast_panel.add_theme_stylebox_override("panel", _make_box(COL_BASALT_BG, COL_EMERALD, 1, 6.0, 2.0))
	_toast_panel.visible = false
	_root.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_lbl.add_theme_font_override("font", title_font)
	_toast_lbl.add_theme_font_size_override("font_size", 5)
	_toast_lbl.add_theme_color_override("font_color", COL_GOLD_TEXT)
	_toast_panel.add_child(_toast_lbl)


func _refresh_category_buttons() -> void:
	for cat_name in _cat_buttons.keys():
		var btn := _cat_buttons[cat_name] as Button
		if not is_instance_valid(btn):
			continue
		var sel := (str(cat_name) == _selected_category)
		btn.add_theme_stylebox_override("normal", _make_box(Color("#342614") if sel else Color("#151923"), COL_AMBER if sel else Color("#5E4830"), 1, 3.0, 1.5))
		btn.add_theme_color_override("font_color", COL_GOLD_TEXT if sel else COL_MUTED)


func _refresh_telemetry_strip() -> void:
	if not is_instance_valid(_telemetry_lbl):
		return
	var t := _collect_live_telemetry()
	var lead_s := "No Party"
	var p_arr: Array = t.get("party", []) as Array
	if not p_arr.is_empty() and p_arr[0] is Dictionary:
		var lm := p_arr[0] as Dictionary
		lead_s = "%s Lv.%d" % [str(lm.get("species_id", "?")).capitalize(), int(lm.get("level", 1))]
	_telemetry_lbl.text = "ZONE: %s  •  POS: %s  •  LEAD: %s  •  %s  •  %d FPS" % [
		str(t.get("zone_id", "title")).to_upper(),
		str(t.get("player_pos", [0, 0])),
		lead_s,
		str(t.get("difficulty_mode", "STANDARD")),
		int(t.get("fps", 60)),
	]


func _refresh_media_strip() -> void:
	if is_instance_valid(_auto_snap_btn):
		_auto_snap_btn.text = "AUTO:ON" if _auto_snap_enabled else "AUTO:OFF"
		_auto_snap_btn.add_theme_color_override("font_color", COL_EMERALD if _auto_snap_enabled else COL_MUTED)
	var preview_img: Image = null
	if not _rec_frames.is_empty():
		preview_img = _rec_frames[0]
		if is_instance_valid(_media_status_lbl):
			_media_status_lbl.text = "VIDEO CLIP: %.1fs (%d frames) + Storyboard + MP4" % [_rec_elapsed_sec, _rec_frames.size()]
			_media_status_lbl.add_theme_color_override("font_color", COL_EMERALD)
	elif has_pending_screenshot():
		preview_img = _pending_screenshot
		if is_instance_valid(_media_status_lbl):
			_media_status_lbl.text = "SCREENSHOT ATTACHED (%dx%d PNG)" % [_pending_screenshot.get_width(), _pending_screenshot.get_height()]
			_media_status_lbl.add_theme_color_override("font_color", Color("#7CEBFF"))
	else:
		if is_instance_valid(_media_status_lbl):
			_media_status_lbl.text = "No clip yet (Auto-Snap will capture screen on SEND)" if _auto_snap_enabled else "No attachment — press [F8] Snap or [F7] Record"
			_media_status_lbl.add_theme_color_override("font_color", COL_MUTED)
	if is_instance_valid(_thumb_rect):
		if preview_img != null and not preview_img.is_empty():
			var sm := preview_img.duplicate() as Image
			sm.resize(64, 40, Image.INTERPOLATE_NEAREST)
			_thumb_rect.texture = ImageTexture.create_from_image(sm)
		else:
			_thumb_rect.texture = null


func _update_rec_pill() -> void:
	if is_instance_valid(_rec_pill_lbl):
		var secs := int(_rec_elapsed_sec)
		_rec_pill_lbl.text = "REC 00:%02d / 00:%02d (%df)  [F7 STOP]" % [secs, int(MAX_VIDEO_DURATION_SEC), _rec_frames.size()]
	if is_instance_valid(_rec_dot):
		_rec_dot.modulate.a = 1.0 if fmod(_rec_blink_t, 0.7) < 0.4 else 0.25


func _append_chat_bubble(bundle: Dictionary) -> void:
	if not is_instance_valid(_chat_feed):
		return
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box(Color("#151B28"), Color("#5C7850"), 1, 5.0, 2.5))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	card.add_child(vb)

	var body_font := MesozoicUIStyle.get_pixel_font()
	var title_font := MesozoicUIStyle.get_title_font()

	var tag_parts: PackedStringArray = ["[%s]" % str(bundle.get("category", "BUG"))]
	if bool(bundle.get("has_screenshot", false)):
		tag_parts.append("SNAP")
	if bool(bundle.get("has_video", false)):
		tag_parts.append("VIDEO %.1fs" % float(bundle.get("video_duration_sec", 0.0)))
	var t_lbl := Label.new()
	t_lbl.text = "%s  •  %s  ✓ COPIED" % [" · ".join(tag_parts), str(bundle.get("report_id", ""))]
	t_lbl.add_theme_font_override("font", title_font)
	t_lbl.add_theme_font_size_override("font_size", 5)
	t_lbl.add_theme_color_override("font_color", COL_EMERALD)
	vb.add_child(t_lbl)

	var m_lbl := Label.new()
	m_lbl.text = str(bundle.get("message", ""))
	m_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m_lbl.add_theme_font_override("font", body_font)
	m_lbl.add_theme_font_size_override("font_size", 5)
	m_lbl.add_theme_color_override("font_color", COL_CREAM)
	vb.add_child(m_lbl)

	_chat_feed.add_child(card)
	call_deferred("_scroll_chat_to_bottom")


func _scroll_chat_to_bottom() -> void:
	if is_instance_valid(_chat_scroll):
		var vbar := _chat_scroll.get_v_scroll_bar()
		if vbar != null:
			_chat_scroll.scroll_vertical = int(vbar.max_value)


func _set_status(txt: String, col: Color = COL_MUTED) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = txt
		_status_lbl.add_theme_color_override("font_color", col)


func _hide_toast_immediately() -> void:
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
		_toast_tween = null
	if is_instance_valid(_toast_panel):
		_toast_panel.visible = false
		_toast_panel.modulate.a = 1.0


func _show_toast(txt: String, accent: Color) -> void:
	if not is_instance_valid(_toast_panel) or not is_instance_valid(_toast_lbl):
		return
	_toast_panel.add_theme_stylebox_override("panel", _make_box(COL_BASALT_BG, accent, 1, 6.0, 2.0))
	_toast_lbl.text = txt
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
	if is_inside_tree():
		_toast_tween = create_tween()
		_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_toast_tween.tween_interval(2.4)
		_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
		_toast_tween.tween_callback(func() -> void:
			if is_instance_valid(_toast_panel):
				_toast_panel.visible = false
		)


func _on_copy_prompt_pressed() -> void:
	if _last_clipboard_prompt.is_empty():
		_set_status("Submit a bug report first to copy its summary prompt!", COL_AMBER)
		return
	if DisplayServer.get_name() != "headless":
		DisplayServer.clipboard_set(_last_clipboard_prompt)
	_set_status("Copied latest bug report prompt to clipboard!", COL_EMERALD)


func _on_open_folder_pressed() -> void:
	var target := _last_report_dir if not _last_report_dir.is_empty() else _resolve_reports_root_dir()
	if DisplayServer.get_name() != "headless" and not target.is_empty():
		OS.shell_open(target)
	_set_status("Opened: %s" % target, Color("#9FD8FF"))
