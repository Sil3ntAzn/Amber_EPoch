class_name BattleTutorialOverlay
extends CanvasLayer

## First-Battle Interactive Tutorial Overlay for BattleArena (Gen 5 Paleo-Tech).
## Runs ONCE per save (gated by GameState.get_flag("battle_tutorial_complete", false)):
##   Step 1 (Battle Start): Pauses arena, spotlights Move Bar & Cooldowns
##   Step 2 (First enemy attack OR 3.0s): Spotlights Arena & Battler (Protect/Substitute)
##   Step 3 (HP < 70% OR 8.0s): Spotlights HUD Badge Row & Switching (SHIELDED/SUB/TRAPPED/PERISH)
## Persistent SKIP TUTORIAL [ESC] button + clean unpause + Field Guide reminder toast.

signal tutorial_step_shown(step_index: int)
signal tutorial_step_dismissed(step_index: int)
signal tutorial_skipped
signal tutorial_completed(was_skipped: bool)

const VIEW_W: float = 384.0
const VIEW_H: float = 240.0

const STEP_CONFIGS: Dictionary = {
	1: {
		"title": "STEP 1/3 — REAL-TIME COOLDOWNS",
		"text": "Steer with [WASD] (or Click) and fire moves with [1-4] or click a Move Card! Watch the Type badge & cooldown rings as moves recharge.",
		"spotlight": Rect2(22.0, 200.0, 194.0, 36.0),
		"card_pos": Vector2(18.0, 44.0),
		"button": "GOT IT  ▶",
	},
	2: {
		"title": "STEP 2/3 — DODGE, GUARD & PARRY",
		"text": "Press [SPACE / Q] to Dodge Roll through telegraphed strikes, or [SHIFT / G / Right-Click] to Guard & trigger a golden Perfect Parry!",
		"spotlight": Rect2(56.0, 56.0, 272.0, 110.0),
		"card_pos": Vector2(18.0, 168.0),
		"button": "GOT IT  ▶",
	},
	3: {
		"title": "STEP 3/3 — CATCHING, SWITCHING & HELP",
		"text": "Press [T] to throw an Amber Orb ([V] swaps Balls, [B] opens Bag), [Z/X/C] to quick-switch partners, or [F1/H] anytime for Controls!",
		"spotlight": Rect2(214.0, 199.0, 152.0, 38.0),
		"card_pos": Vector2(18.0, 92.0),
		"button": "START FIGHTING!  ▶",
	},
}

@export var step2_fallback_seconds: float = 3.0
@export var step3_fallback_seconds: float = 8.0
@export var step3_hp_ratio_threshold: float = 0.70
@export var auto_start_step_1: bool = true
@export var auto_save_flag: bool = true
@export var pause_tree_during_step: bool = true
@export var pixel_font: Font
var pause_handler: Callable = Callable()

var _player_battler: ArenaBattler = null
var _enemy_battler: ArenaBattler = null
var _battle_hud: BattleHUD = null

var _spotlight: _SpotlightCutout = null
var _comms_panel: PanelContainer = null
var _step_title_lbl: Label = null
var _comms_body_lbl: Label = null
var _continue_btn: Button = null
var _skip_btn: Button = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null

var _current_step: int = 0 # 0 = idle/waiting, 1..3 = showing step
var _highest_completed_step: int = 0
var _is_showing_step: bool = false
var _is_finished: bool = false
var _battle_elapsed: float = 0.0
var _enemy_attack_seen: bool = false
var _last_player_hp: int = -1


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 94
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if bool(GameState.get_flag("battle_tutorial_complete", false)):
		_is_finished = true
		queue_free()
		return

	_build_ui()
	_set_step_ui_visible(false)

	if auto_start_step_1:
		call_deferred("show_step", 1)


func _set_overlay_paused(paused: bool) -> void:
	if not pause_tree_during_step:
		return
	if pause_handler.is_valid():
		pause_handler.call(paused)
	elif is_inside_tree() and get_tree() != null:
		get_tree().paused = paused


func _exit_tree() -> void:
	if _is_showing_step:
		_set_overlay_paused(false)
	_is_showing_step = false


func attach_to_arena(player: ArenaBattler, enemy: ArenaBattler, hud: BattleHUD = null) -> void:
	if _is_finished:
		return
	if is_instance_valid(_player_battler) and _player_battler.hp_changed.is_connected(_on_player_hp_changed):
		_player_battler.hp_changed.disconnect(_on_player_hp_changed)

	_player_battler = player
	_enemy_battler = enemy
	_battle_hud = hud
	if is_instance_valid(_player_battler):
		_last_player_hp = _player_battler.hp
		if not _player_battler.hp_changed.is_connected(_on_player_hp_changed):
			_player_battler.hp_changed.connect(_on_player_hp_changed)


func notify_enemy_attack() -> void:
	if _is_finished:
		return
	_enemy_attack_seen = true
	if not _is_showing_step and _highest_completed_step == 1:
		show_step(2)


func get_current_step() -> int:
	return _current_step


func is_showing_step() -> bool:
	return _is_showing_step


func is_finished() -> bool:
	return _is_finished


func show_step(step_index: int) -> void:
	if _is_finished or not STEP_CONFIGS.has(step_index):
		return
	if step_index <= _highest_completed_step:
		return

	_current_step = step_index
	_is_showing_step = true
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_toast"):
		HUDToastManager.dismiss_toast()
	EpochMedalManager.dismiss_active_toast()

	var cfg: Dictionary = STEP_CONFIGS[step_index] as Dictionary
	var spot_rect: Rect2 = cfg["spotlight"] as Rect2
	_spotlight.set_spotlight(spot_rect)
	_step_title_lbl.text = str(cfg["title"])
	_comms_body_lbl.text = str(cfg["text"])
	_continue_btn.text = str(cfg["button"])
	_comms_panel.position = cfg["card_pos"] as Vector2

	_set_step_ui_visible(true)
	_set_overlay_paused(true)

	BattleSFX.play_cue("confirm", self)
	if is_instance_valid(_continue_btn):
		_continue_btn.grab_focus()
	tutorial_step_shown.emit(step_index)


func dismiss_current_step() -> void:
	if not _is_showing_step or _is_finished:
		return
	var finished_step := _current_step
	_highest_completed_step = maxi(_highest_completed_step, finished_step)
	_is_showing_step = false
	_current_step = 0
	_set_step_ui_visible(false)

	_set_overlay_paused(false)

	BattleSFX.play_cue("parry", self)
	tutorial_step_dismissed.emit(finished_step)

	if finished_step >= 3:
		complete_tutorial(false)


func skip_tutorial() -> void:
	if _is_finished:
		return
	tutorial_skipped.emit()
	complete_tutorial(true)


func complete_tutorial(was_skipped: bool = false) -> void:
	if _is_finished:
		return
	_is_finished = true
	_is_showing_step = false
	_current_step = 0
	_set_step_ui_visible(false)

	if is_instance_valid(_player_battler) and _player_battler.hp_changed.is_connected(_on_player_hp_changed):
		_player_battler.hp_changed.disconnect(_on_player_hp_changed)

	_set_overlay_paused(false)

	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("battle_tutorial_completed", true, auto_save_flag)
	BattleSFX.play_cue("cancel" if was_skipped else "level_up", self)
	tutorial_completed.emit(was_skipped)

	_show_field_guide_reminder_toast()


func _show_field_guide_reminder_toast() -> void:
	if not is_instance_valid(_toast_panel):
		queue_free()
		return
	_toast_lbl.text = "TIP: Reopen the Tactical Field Guide anytime from the Pause Menu!"
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(2.4)
	tw.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)


func _on_player_hp_changed(cur_hp: int, max_hp_val: int) -> void:
	if _is_finished:
		return
	var took_hit := (_last_player_hp >= 0 and cur_hp < _last_player_hp)
	_last_player_hp = cur_hp

	if took_hit and not _enemy_attack_seen:
		_enemy_attack_seen = true
		if not _is_showing_step and _highest_completed_step == 1:
			show_step(2)
			return

	var hp_ratio := float(cur_hp) / float(maxi(1, max_hp_val))
	if hp_ratio < step3_hp_ratio_threshold and not _is_showing_step and _highest_completed_step >= 2:
		show_step(3)


func _process(delta: float) -> void:
	if _is_finished or _is_showing_step:
		return
	if is_inside_tree() and get_tree() != null and get_tree().paused:
		return

	_battle_elapsed += delta
	if _highest_completed_step == 1 and (_enemy_attack_seen or _battle_elapsed >= step2_fallback_seconds):
		show_step(2)
	elif _highest_completed_step == 2:
		var low_hp := false
		if is_instance_valid(_player_battler) and _player_battler.max_hp > 0:
			low_hp = (float(_player_battler.hp) / float(_player_battler.max_hp)) < step3_hp_ratio_threshold
		if low_hp or _battle_elapsed >= step3_fallback_seconds:
			show_step(3)


func _unhandled_input(event: InputEvent) -> void:
	if _is_finished:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		skip_tutorial()
		return
	if _is_showing_step and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		dismiss_current_step()


func _set_step_ui_visible(vis: bool) -> void:
	if is_instance_valid(_spotlight):
		_spotlight.visible = vis
	if is_instance_valid(_comms_panel):
		_comms_panel.visible = vis
	if is_instance_valid(_skip_btn):
		_skip_btn.visible = not _is_finished


func _build_ui() -> void:
	var root := Control.new()
	root.name = "TutorialRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Spotlight Cutout Dimmer
	_spotlight = _SpotlightCutout.new()
	_spotlight.name = "SpotlightCutout"
	_spotlight.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_spotlight)

	# Persistent Top-Right Skip Button (beveled muted bronze 9-slice)
	_skip_btn = _make_button("SKIP [ESC]")
	_skip_btn.name = "SkipTutorialButton"
	_skip_btn.position = Vector2(VIEW_W - 72.0, 4.0)
	_skip_btn.size = Vector2(66.0, 14.0)
	_skip_btn.custom_minimum_size = Vector2(66.0, 14.0)
	_skip_btn.add_theme_font_size_override("font_size", 6)
	_skip_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_chamfered_card_9slice(Color("#201D1A"), Color("#785B3C"), 4, 2, 1, false))
	_skip_btn.pressed.connect(skip_tutorial)
	root.add_child(_skip_btn)

	# Prof. Ginkgo Carved-Basalt 9-Slice Comms Transmission Card
	_comms_panel = PanelContainer.new()
	_comms_panel.name = "ValenciusCommsPanel"
	_comms_panel.size = Vector2(348.0, 64.0)
	_comms_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(8, 6, false))
	root.add_child(_comms_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	_comms_panel.add_child(hbox)

	# Mini Prof. Ginkgo Portrait Frame (beveled carved-basalt badge)
	var portrait_box := PanelContainer.new()
	portrait_box.custom_minimum_size = Vector2(40.0, 40.0)
	portrait_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_box.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(Color("#121318"), MesozoicUIStyle.COL_BRONZE_BORDER, 2, 2, 2, true))
	hbox.add_child(portrait_box)

	var portrait_rect := TextureRect.new()
	portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_rect.texture = BW2SpriteAtlas.load_tex("res://assets/characters/bw2/portraits/valencius_portrait.png")
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.custom_minimum_size = Vector2(36.0, 36.0)
	portrait_box.add_child(portrait_rect)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	hbox.add_child(text_col)

	var header_row := HBoxContainer.new()
	text_col.add_child(header_row)

	_step_title_lbl = Label.new()
	_step_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_step_title_lbl, 7, Color(1.0, 0.86, 0.36))
	header_row.add_child(_step_title_lbl)

	_continue_btn = _make_button("GOT IT  ▶")
	_continue_btn.custom_minimum_size = Vector2(74.0, 15.0)
	_continue_btn.pressed.connect(dismiss_current_step)
	header_row.add_child(_continue_btn)

	_comms_body_lbl = Label.new()
	_comms_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_comms_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_label(_comms_body_lbl, 7, Color(0.94, 0.97, 1.0))
	text_col.add_child(_comms_body_lbl)

	# Non-blocking Reminder Toast shown upon Completion / Skip
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "ReminderToast"
	_toast_panel.visible = false
	_toast_panel.position = Vector2(36.0, 174.0)
	_toast_panel.size = Vector2(312.0, 22.0)
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(6, 4, true))
	root.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(_toast_lbl, 6, MesozoicUIStyle.COL_AMBER_BRIGHT)
	_toast_panel.add_child(_toast_lbl)


func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	var f := MesozoicUIStyle.get_pixel_font()
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_chamfered_card_9slice(Color("#3E2810"), MesozoicUIStyle.COL_AMBER_GOLD, 6, 2, 1, false))
	btn.add_theme_stylebox_override("hover", MesozoicUIStyle.make_chamfered_card_9slice(Color("#523616"), MesozoicUIStyle.COL_AMBER_BRIGHT, 6, 2, 1, false))
	btn.add_theme_stylebox_override("focus", MesozoicUIStyle.make_chamfered_card_9slice(Color("#523616"), MesozoicUIStyle.COL_AMBER_BRIGHT, 6, 2, 1, false))
	btn.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	return btn


func _make_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.anti_aliasing = false
	s.set_border_width_all(border_w)
	s.set_content_margin_all(pad)
	return s


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


class _SpotlightCutout extends Control:
	var _rect: Rect2 = Rect2(8.0, 170.0, 248.0, 64.0)
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_STOP

	func set_spotlight(r: Rect2) -> void:
		_rect = r
		queue_redraw()

	func _process(delta: float) -> void:
		if visible:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var dim_col := Color(0.02, 0.03, 0.06, 0.68)
		var r := _rect
		# Four dim panels framing a crisp unobstructed spotlight cutout
		draw_rect(Rect2(0.0, 0.0, VIEW_W, r.position.y), dim_col)
		draw_rect(Rect2(0.0, r.end.y, VIEW_W, maxf(0.0, VIEW_H - r.end.y)), dim_col)
		draw_rect(Rect2(0.0, r.position.y, r.position.x, r.size.y), dim_col)
		draw_rect(Rect2(r.end.x, r.position.y, maxf(0.0, VIEW_W - r.end.x), r.size.y), dim_col)

		# Warm pulsing amber spotlight border
		var pulse := 0.68 + 0.32 * sin(_t * 4.5)
		draw_rect(r, Color(Color("#F4A236"), 0.90 * pulse), false, 2.0)
		draw_rect(r.grow(2.0), Color(Color("#FFE28A"), 0.42 * pulse), false, 1.0)
