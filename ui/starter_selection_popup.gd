class_name StarterSelectionPopup
extends CanvasLayer

## Gen 5 (Black 2 & White 2) Paleo-Tech Holographic Starter Inspection Terminal.
## Allows seamless left/right cycling between Kindlony, Finnyx, and Cycylo with a
## rotating elemental HUD ring, animated Base Stat Bars, signature ability display,
## archetype blurb, and inline YES/NO partner confirmation.

signal starter_cycled(species_id: String)
signal starter_confirmed(species_id: String)
signal cancelled

const STARTER_PROFILES: Array[Dictionary] = [
	{
		"id": "kindlony",
		"name": "KINDLONY",
		"type": "FIRE",
		"ability": "BLAZE",
		"accent": Color(1.0, 0.44, 0.16),
		"secondary": Color(1.0, 0.82, 0.28),
		"role": "HIGH-SPEED STRIKER",
		"blurb": "Blazing raptor sweeper. Awakens volcanic Pyrodon armor under Primal surge.",
	},
	{
		"id": "finnyx",
		"name": "FINNYX",
		"type": "WATER",
		"ability": "TORRENT",
		"accent": Color(0.16, 0.88, 1.0),
		"secondary": Color(0.68, 0.98, 1.0),
		"role": "SPECIAL TACTICIAN",
		"blurb": "Fluid tide-caster with crisp special pressure. Evolves into Tidalyx.",
	},
	{
		"id": "cycylo",
		"name": "CYCYLO",
		"type": "GRASS",
		"ability": "OVERGROW",
		"accent": Color(0.26, 0.92, 0.48),
		"secondary": Color(0.95, 0.86, 0.30),
		"role": "ARMORED VANGUARD",
		"blurb": "Resilient canopy bruiser built to tank hits and awaken Verdalo's crest.",
	},
]

const STAT_DEFS: Array[Array] = [
	["HP",  "hp",     Color(0.35, 0.90, 0.48)],
	["ATK", "atk",    Color(1.0,  0.46, 0.32)],
	["DEF", "def",    Color(0.98, 0.76, 0.28)],
	["SPA", "sp_atk", Color(0.32, 0.82, 1.0)],
	["SPD", "sp_def", Color(0.68, 0.56, 1.0)],
	["SPE", "spd",    Color(0.28, 0.94, 0.84)],
]

@export var initial_species_id: String = "kindlony"
@export var pixel_font: Font
@export var starter_textures: Dictionary = {} # optional species_id -> Texture2D overrides

var _selected_idx: int = 0
var _confirm_open: bool = false
var _stat_tween: Tween = null

var _main_panel: PanelContainer = null
var _tab_buttons: Array[Button] = []
var _prev_btn: Button = null
var _next_btn: Button = null
var _holo_stage: _StarterHoloRingStage = null
var _name_label: Label = null
var _type_pill: PanelContainer = null
var _type_label: Label = null
var _ability_label: Label = null
var _blurb_label: Label = null
var _moves_label: Label = null
var _stat_bars: Dictionary = {}
var _stat_val_labels: Dictionary = {}
var _choose_btn: Button = null
var _close_btn: Button = null

var _confirm_panel: PanelContainer = null
var _confirm_title: Label = null
var _confirm_yes_btn: Button = null
var _confirm_no_btn: Button = null


func _init(start_species_id: String = "kindlony", font: Font = null) -> void:
	if not start_species_id.strip_edges().is_empty():
		initial_species_id = start_species_id.strip_edges().to_lower()
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_selected_idx = _find_species_index(initial_species_id)
	_build_ui()
	_refresh_display(false)
	if is_instance_valid(_choose_btn):
		_choose_btn.grab_focus()


func open_for_species(species_id: String) -> void:
	initial_species_id = species_id.strip_edges().to_lower()
	_selected_idx = _find_species_index(initial_species_id)
	if is_instance_valid(_main_panel):
		_refresh_display(true)


func get_selected_species_id() -> String:
	return str(STARTER_PROFILES[_selected_idx]["id"])


func is_confirmation_open() -> bool:
	return _confirm_open


func cycle_starter(delta_idx: int) -> void:
	if _confirm_open:
		return
	_selected_idx = posmod(_selected_idx + delta_idx, STARTER_PROFILES.size())
	BattleSFX.play_cue("confirm", self)
	_refresh_display(true)
	starter_cycled.emit(get_selected_species_id())


func select_species_by_index(idx: int) -> void:
	if _confirm_open:
		return
	var clamped := clampi(idx, 0, STARTER_PROFILES.size() - 1)
	if clamped == _selected_idx:
		return
	_selected_idx = clamped
	BattleSFX.play_cue("confirm", self)
	_refresh_display(true)
	starter_cycled.emit(get_selected_species_id())


func open_confirmation() -> void:
	if _confirm_open:
		return
	_confirm_open = true
	var prof: Dictionary = STARTER_PROFILES[_selected_idx]
	var accent: Color = prof["accent"] as Color
	_confirm_title.text = "CHOOSE %s AS YOUR PARTNER?" % str(prof["name"])
	_confirm_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.15, 0.99), accent, 2, 7))
	_confirm_panel.visible = true
	BattleSFX.play_cue("parry", self)
	if is_instance_valid(_confirm_yes_btn):
		_confirm_yes_btn.grab_focus()


func cancel_confirmation() -> void:
	if not _confirm_open:
		return
	_confirm_open = false
	_confirm_panel.visible = false
	BattleSFX.play_cue("cancel", self)
	if is_instance_valid(_choose_btn):
		_choose_btn.grab_focus()


func confirm_current_starter() -> void:
	var sp_id := get_selected_species_id()
	_confirm_open = false
	BattleSFX.play_cue("level_up", self)
	starter_confirmed.emit(sp_id)
	queue_free()


func dismiss() -> void:
	BattleSFX.play_cue("cancel", self)
	cancelled.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _confirm_open:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			cancel_confirmation()
		return

	if event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		cycle_starter(-1)
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		cycle_starter(1)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		dismiss()


func _find_species_index(species_id: String) -> int:
	var key := species_id.strip_edges().to_lower()
	for i in range(STARTER_PROFILES.size()):
		if str(STARTER_PROFILES[i]["id"]) == key:
			return i
	return 0


func _build_ui() -> void:
	var root := Control.new()
	root.name = "PopupRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.name = "BackdropDim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	_main_panel = PanelContainer.new()
	_main_panel.name = "TerminalPanel"
	_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.15, 0.97), Color(0.18, 0.92, 0.98), 2, 6))
	margin.add_child(_main_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 4)
	_main_panel.add_child(main_vbox)

	# Top Cycling Tab Header (< | KINDLONY | FINNYX | CYCYLO | >)
	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 4)
	main_vbox.add_child(nav_row)

	_prev_btn = _make_button("◀")
	_prev_btn.custom_minimum_size = Vector2(22.0, 18.0)
	_prev_btn.pressed.connect(cycle_starter.bind(-1))
	nav_row.add_child(_prev_btn)

	_tab_buttons.clear()
	for i in range(STARTER_PROFILES.size()):
		var prof: Dictionary = STARTER_PROFILES[i]
		var tab := _make_button(str(prof["name"]))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0.0, 18.0)
		tab.pressed.connect(select_species_by_index.bind(i))
		nav_row.add_child(tab)
		_tab_buttons.append(tab)

	_next_btn = _make_button("▶")
	_next_btn.custom_minimum_size = Vector2(22.0, 18.0)
	_next_btn.pressed.connect(cycle_starter.bind(1))
	nav_row.add_child(_next_btn)

	# Center Body: Left Holographic Ring Preview + Right Stat Telemetry
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 8)
	main_vbox.add_child(body_hbox)

	# Center-Left: Rotating Holographic Preview Stage
	var holo_panel := PanelContainer.new()
	holo_panel.custom_minimum_size = Vector2(126.0, 0.0)
	holo_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holo_panel.add_theme_stylebox_override("panel", _make_style(Color(0.04, 0.06, 0.11, 0.96), Color(0.24, 0.42, 0.56), 1, 4))
	body_hbox.add_child(holo_panel)

	_holo_stage = _StarterHoloRingStage.new()
	_holo_stage.name = "HoloPreviewStage"
	_holo_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_holo_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holo_panel.add_child(_holo_stage)

	# Center-Right: Name, Type Pill, Signature Ability, Base Stat Bars, Blurb
	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 3)
	body_hbox.add_child(info_vbox)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 5)
	info_vbox.add_child(title_row)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_name_label, 10, Color(1.0, 0.94, 0.60))
	title_row.add_child(_name_label)

	_type_pill = PanelContainer.new()
	_type_label = Label.new()
	_style_label(_type_label, 7, Color.WHITE)
	_type_pill.add_child(_type_label)
	title_row.add_child(_type_pill)

	_ability_label = Label.new()
	_style_label(_ability_label, 7, Color(0.62, 0.94, 1.0))
	info_vbox.add_child(_ability_label)

	# Animated Base Stat Bars (HP, ATK, DEF, SPA, SPD, SPE)
	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 2)
	info_vbox.add_child(stats_vbox)

	for s_def in STAT_DEFS:
		var short_name: String = str(s_def[0])
		var stat_key: String = str(s_def[1])
		var bar_col: Color = s_def[2] as Color

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		stats_vbox.add_child(row)

		var lbl := Label.new()
		lbl.text = short_name
		lbl.custom_minimum_size = Vector2(24.0, 0.0)
		_style_label(lbl, 7, Color(0.82, 0.88, 0.96))
		row.add_child(lbl)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = 0.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0.0, 6.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bg_sb := StyleBoxFlat.new()
		bg_sb.bg_color = Color(0.12, 0.15, 0.22)
		bg_sb.anti_aliasing = false
		bar.add_theme_stylebox_override("background", bg_sb)
		var fill_sb := StyleBoxFlat.new()
		fill_sb.bg_color = bar_col
		fill_sb.anti_aliasing = false
		bar.add_theme_stylebox_override("fill", fill_sb)
		row.add_child(bar)

		var val_lbl := Label.new()
		val_lbl.text = "0"
		val_lbl.custom_minimum_size = Vector2(20.0, 0.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_label(val_lbl, 7, Color(0.95, 0.97, 1.0))
		row.add_child(val_lbl)

		_stat_bars[stat_key] = bar
		_stat_val_labels[stat_key] = val_lbl

	# Compact Archetype Blurb + Starting Moves Preview
	_blurb_label = Label.new()
	_blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_blurb_label, 7, Color(0.84, 0.92, 0.98))
	info_vbox.add_child(_blurb_label)

	_moves_label = Label.new()
	_style_label(_moves_label, 6, Color(0.98, 0.84, 0.42))
	info_vbox.add_child(_moves_label)

	# Bottom Actions Row
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	main_vbox.add_child(action_row)

	_choose_btn = _make_button("★  CHOOSE PARTNER")
	_choose_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choose_btn.custom_minimum_size = Vector2(0.0, 20.0)
	_choose_btn.pressed.connect(open_confirmation)
	action_row.add_child(_choose_btn)

	_close_btn = _make_button("BACK")
	_close_btn.custom_minimum_size = Vector2(68.0, 20.0)
	_close_btn.pressed.connect(dismiss)
	action_row.add_child(_close_btn)

	# Compact Inline Confirmation Modal (CHOOSE [NAME] AS YOUR PARTNER? YES / NO)
	_confirm_panel = PanelContainer.new()
	_confirm_panel.name = "ConfirmPartnerPanel"
	_confirm_panel.visible = false
	_confirm_panel.position = Vector2(68.0, 82.0)
	_confirm_panel.size = Vector2(248.0, 74.0)
	_confirm_panel.z_index = 25
	root.add_child(_confirm_panel)

	var c_vbox := VBoxContainer.new()
	c_vbox.add_theme_constant_override("separation", 6)
	_confirm_panel.add_child(c_vbox)

	_confirm_title = Label.new()
	_confirm_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_confirm_title, 8, Color(1.0, 0.92, 0.46))
	c_vbox.add_child(_confirm_title)

	var c_btn_row := HBoxContainer.new()
	c_btn_row.add_theme_constant_override("separation", 8)
	c_vbox.add_child(c_btn_row)

	_confirm_yes_btn = _make_button("YES — PARTNER UP!")
	_confirm_yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_yes_btn.custom_minimum_size = Vector2(0.0, 20.0)
	_confirm_yes_btn.pressed.connect(confirm_current_starter)
	c_btn_row.add_child(_confirm_yes_btn)

	_confirm_no_btn = _make_button("NO")
	_confirm_no_btn.custom_minimum_size = Vector2(64.0, 20.0)
	_confirm_no_btn.pressed.connect(cancel_confirmation)
	c_btn_row.add_child(_confirm_no_btn)


func _refresh_display(animate_bars: bool) -> void:
	var prof: Dictionary = STARTER_PROFILES[_selected_idx]
	var sp_id: String = str(prof["id"])
	var accent: Color = prof["accent"] as Color
	var secondary: Color = prof["secondary"] as Color

	_main_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.15, 0.97), accent, 2, 6))
	_name_label.text = str(prof["name"])
	_type_label.text = " %s " % str(prof["type"])
	_type_pill.add_theme_stylebox_override("panel", _make_style(accent.darkened(0.62), accent, 1, 2))
	_ability_label.text = "ABILITY: %s  |  %s" % [str(prof["ability"]), str(prof["role"])]
	_blurb_label.text = str(prof["blurb"])

	# Starting Lv.5 Moveset from GameState.SPECIES_LEARNSETS + MoveDatabase
	var moves: Array[String] = GameState.get_default_moves_for_level(sp_id, 5)
	var move_labels: PackedStringArray = []
	for mv_id in moves:
		var mv := MoveDatabase.get_move(mv_id)
		move_labels.append(mv.display_name.to_upper() if mv != null else mv_id.replace("_", " ").to_upper())
	_moves_label.text = "LV.5 MOVES: %s" % ", ".join(move_labels)

	# Update top tab highlights
	for i in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		var tab_accent: Color = STARTER_PROFILES[i]["accent"] as Color
		var active := (i == _selected_idx)
		btn.add_theme_stylebox_override(
			"normal",
			_make_style(tab_accent.darkened(0.68) if active else Color(0.11, 0.14, 0.21), tab_accent if active else Color(0.32, 0.40, 0.52), 2 if active else 1, 2)
		)

	# Update holographic preview ring + texture
	var tex: Texture2D = null
	if starter_textures.has(sp_id) and starter_textures[sp_id] is Texture2D:
		tex = starter_textures[sp_id] as Texture2D
	else:
		tex = BW2SpriteAtlas.get_species_texture(sp_id)
	_holo_stage.set_preview(tex, accent, secondary)

	# Smoothly tween base stat bars from GameState.SPECIES_BASE_DATA
	var sp_data: Dictionary = GameState.SPECIES_BASE_DATA.get(sp_id, {}) as Dictionary
	var base_stats: Dictionary = sp_data.get("base_stats", {}) as Dictionary

	if is_instance_valid(_stat_tween):
		_stat_tween.kill()
	if animate_bars:
		_stat_tween = create_tween().set_parallel(true)

	for s_def in STAT_DEFS:
		var key: String = str(s_def[1])
		var target_val: float = float(int(base_stats.get(key, 50)))
		var bar: ProgressBar = _stat_bars[key] as ProgressBar
		var lbl: Label = _stat_val_labels[key] as Label
		lbl.text = str(int(target_val))
		if animate_bars:
			_stat_tween.tween_property(bar, "value", target_val, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			bar.value = target_val


func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_stylebox_override("normal", _make_style(Color(0.12, 0.16, 0.24), Color(0.38, 0.56, 0.74), 1, 2))
	btn.add_theme_stylebox_override("hover", _make_style(Color(0.18, 0.26, 0.38), Color(0.20, 0.92, 0.98), 1, 2))
	btn.add_theme_stylebox_override("focus", _make_style(Color(0.20, 0.30, 0.42), Color(1.0, 0.86, 0.30), 2, 2))
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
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


class _StarterHoloRingStage extends Control:
	var _accent: Color = Color(1.0, 0.45, 0.18)
	var _secondary: Color = Color(1.0, 0.82, 0.28)
	var _tex: Texture2D = null
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_preview(tex: Texture2D, accent: Color, secondary: Color) -> void:
		_tex = tex
		_accent = accent
		_secondary = secondary
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var pulse := 0.68 + 0.32 * sin(_t * 3.6)

		# Subtle holographic scanline wash
		for sy in range(4, int(size.y) - 4, 4):
			draw_line(Vector2(2.0, float(sy)), Vector2(size.x - 2.0, float(sy)), Color(_accent.r, _accent.g, _accent.b, 0.07), 1.0)

		# Soft elemental backlight
		draw_circle(center, 40.0, Color(_accent.r, _accent.g, _accent.b, 0.14 * pulse))

		# Rotating outer & inner holographic HUD rings
		draw_arc(center, 44.0, _t * 0.75, _t * 0.75 + PI * 1.45, 36, Color(_accent.r, _accent.g, _accent.b, 0.80 * pulse), 2.0)
		draw_arc(center, 35.0, -_t * 1.25, -_t * 1.25 + PI * 1.25, 30, Color(_secondary.r, _secondary.g, _secondary.b, 0.70), 1.2)
		for i in range(8):
			var ang := float(i) * (TAU / 8.0) + _t * 0.45
			draw_line(center + Vector2(cos(ang), sin(ang)) * 39.0, center + Vector2(cos(ang), sin(ang)) * 43.0, _secondary, 1.2)

		# Floating starter sprite or procedural silhouette fallback
		var bob := sin(_t * 3.2) * 3.0
		var pos := center + Vector2(0.0, bob)
		if _tex != null:
			var draw_sz := Vector2(68.0, 68.0)
			draw_texture_rect(_tex, Rect2(pos - draw_sz * 0.5, draw_sz), false, Color(1.0, 1.0, 1.0, 0.96))
		else:
			draw_circle(pos, 18.0, _accent.lerp(Color.WHITE, 0.2))
			draw_circle(pos + Vector2(-6.0, -5.0), 2.5, Color.WHITE)
			draw_circle(pos + Vector2(6.0, -5.0), 2.5, Color.WHITE)

		# Pedestal emitter bar at bottom
		draw_rect(Rect2(center.x - 24.0, size.y - 10.0, 48.0, 4.0), Color(_accent.r, _accent.g, _accent.b, 0.65 * pulse))
