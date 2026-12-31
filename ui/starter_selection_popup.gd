class_name StarterSelectionPopup
extends CanvasLayer

## Carved-Basalt & Amber-Gold HD-2D Starter Selection Showcase (res://ui/starter_selection_popup.gd).
## - Full-screen modal scrim that temporarily hides OverworldHUD / interior control bars so
##   [WASD] Move • [E] Interact • [ESC] Menu never bleeds through.
## - Beveled carved-basalt & hammered-bronze frame, tabs (KINDLONY / FINNYX / CYCYLO),
##   and tactile CHOOSE / CANCEL buttons matching the Kindle Map aesthetic.
## - Sculpted 3-tier basalt pedestal with elemental backdrop particles (embers for Kindlony,
##   water shimmer for Finnyx, drifting leaves for Cycylo), live species cry, and idle hop on switch.
## - Clean recessed stone Poké Ball selector tray with zero label overlap or clipping.

signal starter_cycled(species_id: String)
signal starter_confirmed(species_id: String)
signal cancelled

const STARTER_PROFILES: Array[Dictionary] = [
	{
		"id": "kindlony",
		"name": "KINDLONY",
		"type": "FIRE",
		"ability": "BLAZE",
		"accent": Color("#E86A2C"),
		"secondary": Color("#FFD468"),
		"role": "HIGH-SPEED STRIKER",
		"blurb": "Blazing raptor sweeper. Awakens volcanic Pyrodon armor under Primal surge.",
	},
	{
		"id": "finnyx",
		"name": "FINNYX",
		"type": "WATER",
		"ability": "TORRENT",
		"accent": Color("#38A8F2"),
		"secondary": Color("#A8F4FF"),
		"role": "SPECIAL TACTICIAN",
		"blurb": "Fluid tide-caster with crisp special pressure. Evolves into Mosurge.",
	},
	{
		"id": "cycylo",
		"name": "CYCYLO",
		"type": "GRASS",
		"ability": "OVERGROW",
		"accent": Color("#48B85C"),
		"secondary": Color("#F4E46C"),
		"role": "ARMORED VANGUARD",
		"blurb": "Resilient canopy bruiser built to tank hits and awaken Frillfern's crest.",
	},
]

const STAT_DEFS: Array[Array] = [
	["HP",  "hp",     Color("#4AD86A")],
	["ATK", "atk",    Color("#F26C48")],
	["DEF", "def",    Color("#F2BE42")],
	["SPA", "sp_atk", Color("#48B8F4")],
	["SPD", "sp_def", Color("#987CF2")],
	["SPE", "spd",    Color("#44DFC2")],
]

@export var initial_species_id: String = "kindlony"
@export var pixel_font: Font
@export var starter_textures: Dictionary = {}

var _selected_idx: int = 0
var _confirm_open: bool = false
var _stat_tween: Tween = null
var _hidden_hud_layers: Array[Dictionary] = []

var _main_panel: PanelContainer = null
var _tab_buttons: Array[Button] = []
var _prev_btn: Button = null
var _next_btn: Button = null
var _holo_stage: _StarterPedestalStage = null
var _info_vbox: VBoxContainer = null
var _ball_tray_host: Control = null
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
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if pixel_font == null:
		pixel_font = BattleHUD.get_display_font()
	_selected_idx = _find_species_index(initial_species_id)
	_suppress_overworld_huds()
	_build_ui()
	_refresh_display(false)
	if is_instance_valid(_holo_stage):
		_holo_stage.trigger_hop()
	if AudioManager != null:
		AudioManager.play_cry(get_selected_species_id())
	if is_instance_valid(_choose_btn):
		_choose_btn.call_deferred("grab_focus")


func _exit_tree() -> void:
	_restore_overworld_huds()


func _suppress_overworld_huds() -> void:
	## Temporarily hides OverworldHUD / interior HUD layers so [WASD] Move • [E] Interact
	## never peeks out underneath the full-screen modal scrim while Starter Showcase is open.
	_hidden_hud_layers.clear()
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var queue: Array[Node] = [tree.root]
	while not queue.is_empty():
		var cur: Node = queue.pop_back()
		if cur == self:
			continue
		if cur is CanvasLayer:
			var cl := cur as CanvasLayer
			var lname := cl.name.to_lower()
			var is_ow_hud := (
				lname.contains("hud")
				or lname.contains("controlbar")
				or lname.contains("hint")
				or lname.contains("ribbon")
				or cl.find_child("ControlHintBar", true, false) != null
				or cl.find_child("ZoneLocationRibbon", true, false) != null
			)
			if is_ow_hud and cl.visible:
				_hidden_hud_layers.append({ "node": cl, "was_visible": true })
				cl.visible = false
				continue
		for ch in cur.get_children():
			queue.append(ch)


func _restore_overworld_huds() -> void:
	for entry in _hidden_hud_layers:
		var cl := entry.get("node") as CanvasLayer
		if is_instance_valid(cl):
			cl.visible = bool(entry.get("was_visible", true))
	_hidden_hud_layers.clear()


func open_for_species(species_id: String) -> void:
	initial_species_id = species_id.strip_edges().to_lower()
	_selected_idx = _find_species_index(initial_species_id)
	if is_instance_valid(_main_panel):
		_refresh_display(true)
		if is_instance_valid(_holo_stage):
			_holo_stage.trigger_hop()


func get_selected_species_id() -> String:
	return str(STARTER_PROFILES[_selected_idx]["id"])


func is_confirmation_open() -> bool:
	return _confirm_open


func cycle_starter(delta_idx: int) -> void:
	if _confirm_open:
		return
	_selected_idx = posmod(_selected_idx + delta_idx, STARTER_PROFILES.size())
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
		AudioManager.play_cry(get_selected_species_id())
	else:
		BattleSFX.play_cue("confirm", self)
	_refresh_display(true)
	if is_instance_valid(_holo_stage):
		_holo_stage.trigger_hop()
	starter_cycled.emit(get_selected_species_id())


func select_species_by_index(idx: int) -> void:
	if _confirm_open:
		return
	var clamped := clampi(idx, 0, STARTER_PROFILES.size() - 1)
	if clamped == _selected_idx:
		if is_instance_valid(_holo_stage):
			_holo_stage.trigger_hop()
		if AudioManager != null:
			AudioManager.play_cry(get_selected_species_id())
		return
	_selected_idx = clamped
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
		AudioManager.play_cry(get_selected_species_id())
	else:
		BattleSFX.play_cue("confirm", self)
	_refresh_display(true)
	if is_instance_valid(_holo_stage):
		_holo_stage.trigger_hop()
	starter_cycled.emit(get_selected_species_id())


func open_confirmation() -> void:
	if _confirm_open:
		return
	_confirm_open = true
	var prof: Dictionary = STARTER_PROFILES[_selected_idx]
	_confirm_title.text = "CHOOSE %s AS YOUR PARTNER?" % str(prof["name"])
	_confirm_panel.add_theme_stylebox_override("panel", _make_basalt_style(Color(0.088, 0.096, 0.128, 0.99), Color("#E0AE4C"), 2, 5, 10, 8))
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
	if AudioManager != null:
		AudioManager.play_cry(sp_id, 1.04)
	BattleSFX.play_cue("level_up", self)
	starter_confirmed.emit(sp_id)
	queue_free()


func dismiss() -> void:
	BattleSFX.play_cue("cancel", self)
	cancelled.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if _confirm_open:
			if k.keycode == KEY_ESCAPE or k.keycode == KEY_X:
				get_viewport().set_input_as_handled()
				cancel_confirmation()
			elif k.keycode == KEY_E or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER or k.keycode == KEY_SPACE:
				if not (is_instance_valid(_confirm_no_btn) and _confirm_no_btn.has_focus()):
					get_viewport().set_input_as_handled()
					confirm_current_starter()
			elif k.keycode == KEY_LEFT or k.keycode == KEY_A or k.keycode == KEY_RIGHT or k.keycode == KEY_D:
				get_viewport().set_input_as_handled()
				if is_instance_valid(_confirm_yes_btn) and _confirm_yes_btn.has_focus() and is_instance_valid(_confirm_no_btn):
					_confirm_no_btn.grab_focus()
				elif is_instance_valid(_confirm_yes_btn):
					_confirm_yes_btn.grab_focus()
			return
		if k.keycode == KEY_LEFT or k.keycode == KEY_A:
			get_viewport().set_input_as_handled()
			cycle_starter(-1)
		elif k.keycode == KEY_RIGHT or k.keycode == KEY_D:
			get_viewport().set_input_as_handled()
			cycle_starter(1)
		elif k.keycode == KEY_ESCAPE or k.keycode == KEY_X:
			get_viewport().set_input_as_handled()
			dismiss()
		elif k.keycode == KEY_E or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER or k.keycode == KEY_SPACE:
			if not (is_instance_valid(_close_btn) and _close_btn.has_focus()):
				get_viewport().set_input_as_handled()
				open_confirmation()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		if _confirm_open:
			if jb.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				cancel_confirmation()
			elif jb.button_index == JOY_BUTTON_A:
				if not (is_instance_valid(_confirm_no_btn) and _confirm_no_btn.has_focus()):
					get_viewport().set_input_as_handled()
					confirm_current_starter()
				else:
					get_viewport().set_input_as_handled()
					cancel_confirmation()
			elif jb.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
				get_viewport().set_input_as_handled()
				if is_instance_valid(_confirm_yes_btn) and _confirm_yes_btn.has_focus() and is_instance_valid(_confirm_no_btn):
					_confirm_no_btn.grab_focus()
				elif is_instance_valid(_confirm_yes_btn):
					_confirm_yes_btn.grab_focus()
			return
		match jb.button_index:
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
				get_viewport().set_input_as_handled()
				cycle_starter(-1)
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
				get_viewport().set_input_as_handled()
				cycle_starter(1)
			JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				dismiss()
			JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				open_confirmation()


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
	var custom_theme := HD2DMasterRig.get_global_ui_theme()
	if custom_theme != null:
		root.theme = custom_theme
	add_child(root)

	# Full-screen rich obsidian scrim completely blocking any overworld UI bleed-through
	var dim := ColorRect.new()
	dim.name = "BackdropDim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.025, 0.028, 0.044, 0.90)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	# Carved-Basalt & Hammered-Bronze Outer Frame matching the Kindle Map!
	_main_panel = PanelContainer.new()
	_main_panel.name = "TerminalPanel"
	_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_panel.add_theme_stylebox_override("panel", _make_basalt_style(Color(0.082, 0.090, 0.120, 0.98), Color("#D2A04A"), 2, 5, 7, 6))
	margin.add_child(_main_panel)

	# Carved bronze corner rivets & upper bevel sheen overlaid onto outer frame
	var frame_trim := Control.new()
	frame_trim.name = "ShowcaseFrameTrim"
	frame_trim.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_trim.draw.connect(_draw_showcase_frame_trim.bind(frame_trim))
	_main_panel.add_child(frame_trim)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 4)
	_main_panel.add_child(main_vbox)

	# Top Cycling Carved-Basalt Tab Header (< | KINDLONY | FINNYX | CYCYLO | >)
	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 4)
	main_vbox.add_child(nav_row)

	_prev_btn = _make_button("<")
	_prev_btn.custom_minimum_size = Vector2(20.0, 17.0)
	_prev_btn.pressed.connect(cycle_starter.bind(-1))
	nav_row.add_child(_prev_btn)

	_tab_buttons.clear()
	for i in range(STARTER_PROFILES.size()):
		var prof: Dictionary = STARTER_PROFILES[i]
		var tab := _make_button(str(prof["name"]))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0.0, 17.0)
		tab.pressed.connect(select_species_by_index.bind(i))
		nav_row.add_child(tab)
		_tab_buttons.append(tab)

	_next_btn = _make_button(">")
	_next_btn.custom_minimum_size = Vector2(20.0, 17.0)
	_next_btn.pressed.connect(cycle_starter.bind(1))
	nav_row.add_child(_next_btn)

	# Center Body: Left Sculpted Stone Creature Pedestal + Right Stat Telemetry & Poké Ball Tray
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 7)
	main_vbox.add_child(body_hbox)

	# Center-Left: Recessed Carved-Stone Pedestal Alcove with Elemental Particles!
	var pedestal_frame := PanelContainer.new()
	pedestal_frame.name = "CreaturePedestalAlcove"
	pedestal_frame.custom_minimum_size = Vector2(128.0, 0.0)
	pedestal_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var alcove_sb := _make_basalt_style(Color(0.056, 0.062, 0.088, 0.98), Color("#8B6D38"), 1, 4, 2, 2)
	alcove_sb.border_width_bottom = 2
	pedestal_frame.add_theme_stylebox_override("panel", alcove_sb)
	body_hbox.add_child(pedestal_frame)

	_holo_stage = _StarterPedestalStage.new()
	_holo_stage.name = "HoloPreviewStage"
	_holo_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_holo_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pedestal_frame.add_child(_holo_stage)

	# Center-Right: Name, Type Pill, Signature Ability, Base Stat Bars, Blurb, Recessed Poké Ball Tray
	_info_vbox = VBoxContainer.new()
	_info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_info_vbox.add_theme_constant_override("separation", 2)
	body_hbox.add_child(_info_vbox)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 5)
	_info_vbox.add_child(title_row)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_name_label, 10, Color("#FFE89C"))
	title_row.add_child(_name_label)

	_type_pill = PanelContainer.new()
	_type_label = Label.new()
	_style_label(_type_label, 6, Color.WHITE)
	_type_pill.add_child(_type_label)
	title_row.add_child(_type_pill)

	_ability_label = Label.new()
	_style_label(_ability_label, 6, Color("#E6C88C"))
	_info_vbox.add_child(_ability_label)

	# Animated Base Stat Bars (HP, ATK, DEF, SPA, SPD, SPE) inside recessed stone tracks
	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 2)
	_info_vbox.add_child(stats_vbox)

	for s_def in STAT_DEFS:
		var short_name: String = str(s_def[0])
		var stat_key: String = str(s_def[1])
		var bar_col: Color = s_def[2] as Color

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		stats_vbox.add_child(row)

		var lbl := Label.new()
		lbl.text = short_name
		lbl.custom_minimum_size = Vector2(22.0, 0.0)
		_style_label(lbl, 6, Color("#CFC4AE"))
		row.add_child(lbl)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = 0.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0.0, 5.5)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bg_sb := StyleBoxFlat.new()
		bg_sb.bg_color = Color(0.055, 0.062, 0.088, 0.96)
		bg_sb.border_color = Color(0.42, 0.34, 0.22, 0.55)
		bg_sb.set_border_width_all(1)
		bg_sb.set_corner_radius_all(1)
		bg_sb.anti_aliasing = false
		bar.add_theme_stylebox_override("background", bg_sb)
		var fill_sb := StyleBoxFlat.new()
		fill_sb.bg_color = bar_col
		fill_sb.set_corner_radius_all(1)
		fill_sb.anti_aliasing = false
		bar.add_theme_stylebox_override("fill", fill_sb)
		row.add_child(bar)

		var val_lbl := Label.new()
		val_lbl.text = "0"
		val_lbl.custom_minimum_size = Vector2(18.0, 0.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_label(val_lbl, 6, Color("#F8F2E4"))
		row.add_child(val_lbl)

		_stat_bars[stat_key] = bar
		_stat_val_labels[stat_key] = val_lbl

	# Compact Archetype Blurb + Starting Moves Preview
	_blurb_label = Label.new()
	_blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_blurb_label, 6, Color("#DDD4C4"))
	_info_vbox.add_child(_blurb_label)

	_moves_label = Label.new()
	_style_label(_moves_label, 6, Color("#FFB84D"))
	_info_vbox.add_child(_moves_label)

	# Dedicated mount container for the Recessed Poké Ball Selector Tray (clean padding, zero label overlap!)
	_ball_tray_host = VBoxContainer.new()
	_ball_tray_host.name = "StarterBallTrayHost"
	_ball_tray_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ball_tray_host.alignment = BoxContainer.ALIGNMENT_END
	_info_vbox.add_child(_ball_tray_host)

	# Bottom Actions Row — Beveled Hammered-Gold CHOOSE button + Carved-Basalt CANCEL button
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	main_vbox.add_child(action_row)

	_choose_btn = _make_button("CHOOSE KINDLONY")
	_choose_btn.name = "ChooseStarterButton"
	_choose_btn.icon = PaleodexNewEntryUI._make_gold_star_icon()
	_choose_btn.expand_icon = false
	_choose_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_choose_btn.add_theme_constant_override("h_separation", 5)
	_choose_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choose_btn.custom_minimum_size = Vector2(0.0, 20.0)
	_choose_btn.add_theme_stylebox_override("normal", _make_basalt_style(Color(0.26, 0.19, 0.08, 0.98), Color("#F0BE52"), 1, 4, 8, 2))
	_choose_btn.add_theme_stylebox_override("hover", _make_basalt_style(Color(0.36, 0.25, 0.10, 0.98), Color("#FFE284"), 1, 4, 8, 2))
	_choose_btn.add_theme_stylebox_override("focus", _make_basalt_style(Color(0.34, 0.24, 0.09, 0.98), Color("#FFE284"), 2, 4, 8, 2))
	_choose_btn.add_theme_color_override("font_color", Color("#FFF4CE"))
	_choose_btn.pressed.connect(open_confirmation)
	action_row.add_child(_choose_btn)

	_close_btn = _make_button("CANCEL")
	_close_btn.name = "CancelStarterButton"
	_close_btn.custom_minimum_size = Vector2(68.0, 20.0)
	_close_btn.add_theme_stylebox_override("normal", _make_basalt_style(Color(0.11, 0.12, 0.16, 0.96), Color("#8B6D38"), 1, 4, 6, 2))
	_close_btn.add_theme_stylebox_override("hover", _make_basalt_style(Color(0.18, 0.15, 0.14, 0.98), Color("#D2A04A"), 1, 4, 6, 2))
	_close_btn.add_theme_color_override("font_color", Color("#E4DAC8"))
	_close_btn.pressed.connect(dismiss)
	action_row.add_child(_close_btn)

	# Inline Confirmation Modal (Carved-Basalt & Amber-Gold!)
	_confirm_panel = PanelContainer.new()
	_confirm_panel.name = "ConfirmPartnerPanel"
	_confirm_panel.visible = false
	_confirm_panel.position = Vector2(68.0, 82.0)
	_confirm_panel.size = Vector2(248.0, 76.0)
	_confirm_panel.z_index = 25
	root.add_child(_confirm_panel)

	var c_vbox := VBoxContainer.new()
	c_vbox.add_theme_constant_override("separation", 6)
	_confirm_panel.add_child(c_vbox)

	_confirm_title = Label.new()
	_confirm_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_confirm_title, 8, Color("#FFE688"))
	c_vbox.add_child(_confirm_title)

	var c_btn_row := HBoxContainer.new()
	c_btn_row.add_theme_constant_override("separation", 8)
	c_vbox.add_child(c_btn_row)

	_confirm_yes_btn = _make_button("YES — PARTNER UP!")
	_confirm_yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_yes_btn.custom_minimum_size = Vector2(0.0, 20.0)
	_confirm_yes_btn.add_theme_stylebox_override("normal", _make_basalt_style(Color(0.28, 0.20, 0.08, 0.98), Color("#F0BE52"), 1, 4, 6, 2))
	_confirm_yes_btn.add_theme_stylebox_override("focus", _make_basalt_style(Color(0.36, 0.25, 0.10, 0.98), Color("#FFE284"), 2, 4, 6, 2))
	_confirm_yes_btn.pressed.connect(confirm_current_starter)
	c_btn_row.add_child(_confirm_yes_btn)

	_confirm_no_btn = _make_button("NO")
	_confirm_no_btn.custom_minimum_size = Vector2(64.0, 20.0)
	_confirm_no_btn.pressed.connect(cancel_confirmation)
	c_btn_row.add_child(_confirm_no_btn)


func _draw_showcase_frame_trim(ctrl: Control) -> void:
	if not is_instance_valid(ctrl):
		return
	var s := ctrl.size
	if s.x < 16.0 or s.y < 16.0:
		return
	ctrl.draw_line(Vector2(6.0, 2.5), Vector2(s.x - 6.0, 2.5), Color(1.0, 0.92, 0.68, 0.22), 1.0)
	var rv := Color("#E8B952")
	var dk := Color("#5A421E")
	for pt: Vector2 in [
		Vector2(5.5, 5.5),
		Vector2(s.x - 5.5, 5.5),
		Vector2(5.5, s.y - 6.0),
		Vector2(s.x - 5.5, s.y - 6.0),
	]:
		ctrl.draw_circle(pt, 2.0, dk)
		ctrl.draw_circle(pt, 1.2, rv)


func _refresh_display(animate_bars: bool) -> void:
	var prof: Dictionary = STARTER_PROFILES[_selected_idx]
	var sp_id: String = str(prof["id"])
	var accent: Color = prof["accent"] as Color
	var secondary: Color = prof["secondary"] as Color

	_main_panel.add_theme_stylebox_override("panel", _make_basalt_style(Color(0.082, 0.090, 0.120, 0.98), Color("#D2A04A").lerp(accent, 0.18), 2, 5, 7, 6))
	_name_label.text = str(prof["name"])
	if is_instance_valid(_choose_btn):
		_choose_btn.text = "CHOOSE %s" % str(prof["name"])
	_type_label.text = " %s " % str(prof["type"])
	var tp_sb := _make_basalt_style(accent.darkened(0.42), accent.lightened(0.24), 1, 3, 4, 1)
	tp_sb.border_width_bottom = 1
	_type_pill.add_theme_stylebox_override("panel", tp_sb)
	_ability_label.text = "ABILITY: %s  •  %s" % [str(prof["ability"]), str(prof["role"])]
	_blurb_label.text = str(prof["blurb"])

	# Starting Lv.5 Moveset
	var moves: Array[String] = GameState.get_default_moves_for_level(sp_id, 5)
	var move_labels: PackedStringArray = []
	for mv_id in moves:
		var mv := MoveDatabase.get_move(mv_id)
		move_labels.append(mv.display_name.to_upper() if mv != null else mv_id.replace("_", " ").to_upper())
	_moves_label.text = "LV.5 MOVES: %s" % ", ".join(move_labels)

	# Update carved-basalt top tab highlights
	for i in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		var tab_accent: Color = STARTER_PROFILES[i]["accent"] as Color
		var active := (i == _selected_idx)
		var bg := Color(0.18, 0.14, 0.09, 0.98).lerp(tab_accent.darkened(0.55), 0.45) if active else Color(0.10, 0.11, 0.148, 0.94)
		var bd := Color("#F0BE52").lerp(tab_accent, 0.35) if active else Color("#6C5630")
		btn.add_theme_stylebox_override("normal", _make_basalt_style(bg, bd, 1, 3, 4, 1))
		btn.add_theme_color_override("font_color", Color("#FFF3CC") if active else Color("#BDB29E"))

	# Update sculpted stone pedestal + elemental particles + texture
	var tex: Texture2D = null
	if starter_textures.has(sp_id) and starter_textures[sp_id] is Texture2D:
		tex = starter_textures[sp_id] as Texture2D
	else:
		tex = BW2SpriteAtlas.get_species_texture(sp_id)
	_holo_stage.set_preview(sp_id, tex, accent, secondary)

	# Smoothly tween base stat bars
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
	btn.focus_mode = Control.FOCUS_ALL
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_stylebox_override("normal", _make_basalt_style(Color(0.11, 0.12, 0.16, 0.95), Color("#8B6D38"), 1, 3, 4, 1))
	btn.add_theme_stylebox_override("hover", _make_basalt_style(Color(0.18, 0.15, 0.12, 0.98), Color("#E6B84C"), 1, 3, 4, 1))
	btn.add_theme_stylebox_override("focus", _make_basalt_style(Color(0.20, 0.16, 0.10, 0.98), Color("#FFE284"), 2, 3, 4, 1))
	btn.add_theme_color_override("font_color", Color("#F5EFE4"))
	btn.add_theme_color_override("font_hover_color", Color("#FFF6D8"))
	btn.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.90))
	btn.add_theme_constant_override("outline_size", 1)
	return btn


func _make_basalt_style(bg: Color, border: Color, border_w: int = 1, radius: int = 4, pad_h: int = 5, pad_v: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.anti_aliasing = false
	s.border_width_left = border_w
	s.border_width_right = border_w
	s.border_width_top = border_w
	s.border_width_bottom = border_w + 1
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.44)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0.0, 1.0)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s


func _make_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	return _make_basalt_style(bg, border, border_w, 3, pad, pad)


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.90))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


class _StarterPedestalStage extends Control:
	var _species_id: String = "kindlony"
	var _accent: Color = Color("#E86A2C")
	var _secondary: Color = Color("#FFD468")
	var _tex: Texture2D = null
	var _t: float = 0.0
	var _hop_timer: float = 0.0
	var _particles: Array[Dictionary] = []

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_seed_particles()

	func set_preview(species_id: String, tex: Texture2D, accent: Color, secondary: Color) -> void:
		_species_id = species_id
		_tex = tex
		_accent = accent
		_secondary = secondary
		_seed_particles()
		queue_redraw()

	func trigger_hop() -> void:
		_hop_timer = 0.36

	func _seed_particles() -> void:
		_particles.clear()
		for i in range(18):
			_particles.append({
				"x": fmod(float(i) * 37.13 + 11.0, 114.0) + 6.0,
				"y": fmod(float(i) * 29.7 + 9.0, 146.0) + 8.0,
				"spd": 12.0 + float(i % 5) * 5.0,
				"phase": float(i) * 1.17,
				"sz": 1.6 + float(i % 3) * 0.7,
			})

	func _process(delta: float) -> void:
		_t += delta
		if _hop_timer > 0.0:
			_hop_timer = maxf(0.0, _hop_timer - delta)
		for p in _particles:
			var py: float = float(p["y"])
			var spd: float = float(p["spd"])
			if _species_id == "cycylo":
				# Gently drifting leaves moving diagonally downward
				py += spd * 0.55 * delta
				p["x"] = fmod(float(p["x"]) + sin(_t * 2.2 + float(p["phase"])) * 10.0 * delta + maxf(100.0, size.x), maxf(100.0, size.x))
				if py > maxf(130.0, size.y - 8.0):
					py = 6.0
			else:
				# Rising embers (Kindlony) or water shimmer bubbles (Finnyx)
				py -= spd * delta
				if py < 6.0:
					py = maxf(120.0, size.y - 16.0)
			p["y"] = py
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var ped_y := h - 24.0
		var pulse := 0.78 + 0.22 * sin(_t * 3.2)

		# Deep carved-basalt stone alcove backdrop with soft elemental aura gradient
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.052, 0.058, 0.082, 1.0))
		draw_circle(Vector2(cx, ped_y - 42.0), 54.0, Color(_accent.r, _accent.g, _accent.b, 0.14 * pulse))
		draw_circle(Vector2(cx, ped_y - 38.0), 32.0, Color(_secondary.r, _secondary.g, _secondary.b, 0.10 * pulse))
		# Subtle carved stone arch relief behind the starter
		draw_arc(Vector2(cx, 54.0), 46.0, PI, TAU, 28, Color(0.66, 0.52, 0.30, 0.30), 1.4, true)
		draw_line(Vector2(cx - 46.0, 54.0), Vector2(cx - 46.0, ped_y + 2.0), Color(0.55, 0.44, 0.26, 0.24), 1.2)
		draw_line(Vector2(cx + 46.0, 54.0), Vector2(cx + 46.0, ped_y + 2.0), Color(0.55, 0.44, 0.26, 0.24), 1.2)

		# Elemental backdrop particles (volcanic embers / coastal water shimmer / drifting forest leaves)
		for p in _particles:
			var px: float = clampf(float(p["x"]), 4.0, w - 4.0)
			var py: float = clampf(float(p["y"]), 4.0, h - 6.0)
			var ph: float = float(p["phase"])
			var sz: float = float(p["sz"])
			var a := 0.35 + 0.48 * (0.5 + 0.5 * sin(_t * 3.8 + ph))
			if _species_id == "kindlony":
				var ex := px + sin(_t * 2.8 + ph) * 3.2
				draw_rect(Rect2(ex, py, sz, sz), Color(1.0, 0.56, 0.18, a))
				draw_rect(Rect2(ex + 0.4, py + 0.4, sz * 0.5, sz * 0.5), Color(1.0, 0.94, 0.58, a))
			elif _species_id == "finnyx":
				var bx := px + sin(_t * 2.0 + ph) * 2.4
				draw_arc(Vector2(bx, py), sz * 0.9, 0.0, TAU, 10, Color(0.54, 0.90, 1.0, a * 0.85), 0.9)
				draw_rect(Rect2(bx - 0.8, py - 0.8, 1.0, 1.0), Color(0.92, 0.99, 1.0, a))
			else:
				var lx := px + sin(_t * 2.2 + ph) * 4.0
				draw_rect(Rect2(lx, py, sz * 1.4, sz * 0.85), Color(0.34, 0.88, 0.44, a))
				draw_rect(Rect2(lx + 0.6, py + 0.2, sz * 0.6, sz * 0.4), Color(0.88, 0.98, 0.56, a * 0.9))

		# Sculpted 3-Tier Carved-Basalt Stone Pedestal with inlaid glowing elemental rune band!
		# Base shadow
		_draw_ell(Vector2(cx, ped_y + 11.0), 46.0, 10.5, Color(0.01, 0.01, 0.02, 0.65))
		# Lower plinth tier
		draw_rect(Rect2(cx - 40.0, ped_y + 2.0, 80.0, 9.0), Color(0.11, 0.12, 0.16, 0.98))
		draw_rect(Rect2(cx - 40.0, ped_y + 2.0, 80.0, 9.0), Color(0.58, 0.46, 0.26, 0.72), false, 1.0)
		# Inlaid glowing elemental energy channel across plinth
		draw_rect(Rect2(cx - 34.0, ped_y + 5.5, 68.0, 2.2), Color(_accent.r, _accent.g, _accent.b, 0.78 * pulse))
		# Sculpted upper oval stone slab
		_draw_ell(Vector2(cx, ped_y), 41.0, 10.0, Color(0.17, 0.18, 0.23, 0.98))
		_draw_ell_outline(Vector2(cx, ped_y), 41.0, 10.0, Color("#C89B4B"), 1.2)
		_draw_ell(Vector2(cx, ped_y - 0.6), 31.0, 7.2, Color(0.22, 0.24, 0.30, 0.95))
		_draw_ell_outline(Vector2(cx, ped_y - 0.6), 31.0, 7.2, Color(_accent.r, _accent.g, _accent.b, 0.62 * pulse), 1.0)
		# Soft water ripples on Finnyx pedestal
		if _species_id == "finnyx":
			var rip := fmod(_t * 0.9, 1.0)
			_draw_ell_outline(Vector2(cx, ped_y - 0.6), lerpf(12.0, 36.0, rip), lerpf(3.0, 8.5, rip), Color(0.62, 0.94, 1.0, (1.0 - rip) * 0.55), 1.0)

		# Grounded shadow + crisp 1:1 native pixel-art Starter Sprite (zero fractional downscale!)
		var hop_u := 1.0 - (_hop_timer / 0.36) if _hop_timer > 0.0 else 0.0
		var hop_y := roundf(sin(hop_u * PI) * 10.0) if _hop_timer > 0.0 else 0.0
		var idle_bob := roundf(sin(_t * 3.0) * 1.0)
		var sh_scale := lerpf(1.0, 0.68, hop_y / 10.0)
		_draw_ell(Vector2(cx, ped_y - 1.5), 18.0 * sh_scale, 4.4 * sh_scale, Color(0.02, 0.02, 0.04, 0.58))

		var sprite_base := Vector2(roundf(cx), roundf(ped_y - 38.0 - hop_y + idle_bob))
		if _tex != null:
			var draw_sz := _tex.get_size()
			var draw_pos := Vector2(roundf(sprite_base.x - draw_sz.x * 0.5), roundf(sprite_base.y - draw_sz.y * 0.5))
			draw_texture_rect(_tex, Rect2(draw_pos, draw_sz), false, Color.WHITE)
		else:
			draw_circle(sprite_base, 18.0, _accent.lerp(Color.WHITE, 0.2))

	func _draw_ell(center: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(24):
			var a := float(i) * TAU / 24.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _draw_ell_outline(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
		var pts := PackedVector2Array()
		for i in range(25):
			var a := float(i) * TAU / 24.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, col, width)
