class_name ExpeditionMapPopup
extends CanvasLayer

## Gen 5 Paleo-Tech 4-Floor Branching Underground Expedition Map (res://ui/expedition_map_popup.gd).
## Renders:
##  - Procedural _draw() glowing cyan/amber tunnel lines connecting Floors 1–3 to Floor 4's Apex Lair.
##  - Type Icon + Silhouette badges on every fork node so solo players can route toward Boss counters.
##  - Top status strip with 4 Amber Hearts (shared expedition lives) & carryover HP of all 3 rentals.
##  - Interactive Utility Side-Node panel (Field Medic, Relic Scavenger, Rogue Scientist, Amber Splicer).
##  - Wired with UIFocusHelper & InputPromptPill.

signal node_battle_requested(node: Dictionary, battle_context: Dictionary)
signal utility_resolved(utility_id: String, result: Dictionary)
signal expedition_aborted

const COLOR_OBSIDIAN: Color = Color("#1A1B20")
const COLOR_CARD: Color = Color("#14151B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_CYAN: Color = Color("#C89B4B")
const COLOR_EMERALD: Color = Color(0.38, 0.88, 0.56, 1.0)
const COLOR_RED: Color = Color(0.92, 0.36, 0.38, 1.0)

const TYPE_COLORS: Dictionary = {
	"fire":     Color(1.0, 0.44, 0.18),
	"water":    Color(0.20, 0.72, 1.0),
	"grass":    Color(0.28, 0.90, 0.46),
	"electric": Color(1.0, 0.88, 0.22),
	"ice":      Color(0.56, 0.92, 1.0),
	"dragon":   Color(0.64, 0.42, 1.0),
	"steel":    Color(0.70, 0.78, 0.88),
	"rock":     Color(0.84, 0.68, 0.40),
	"ground":   Color(0.86, 0.62, 0.32),
	"psychic":  Color(0.98, 0.46, 0.78),
	"ghost":    Color(0.58, 0.42, 0.88),
	"bug":      Color(0.68, 0.88, 0.24),
	"dark":     Color(0.54, 0.48, 0.62),
}

@export var pixel_font: Font

var manager: ExpeditionManager = null

var _root: Control = null
var _panel: PanelContainer = null
var _hearts_lbl: Label = null
var _floor_lbl: Label = null
var _squad_lbl: Label = null
var _status_lbl: Label = null
var _graph_canvas: _ExpeditionGraphCanvas = null
var _node_buttons: Array[Button] = []
var _node_button_meta: Array[Dictionary] = []
var _utility_panel: PanelContainer = null
var _utility_vbox: VBoxContainer = null
var _selected_relic_id: String = "leftovers"
var _splicer_head_slot: int = 0


func _init(exp_manager: ExpeditionManager = null, font: Font = null) -> void:
	manager = exp_manager
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	if manager == null:
		manager = ExpeditionManager.new()
		manager.begin_expedition()
		for r in range(3):
			manager.select_draft_rental(r, 0)
	_build_ui()
	refresh_map()
	call_deferred("_reposition_node_buttons")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		abort_expedition()


func refresh_map() -> void:
	if manager == null:
		return
	if is_instance_valid(_hearts_lbl):
		var full_h := "★".repeat(manager.lives_left)
		var empty_h := "☆".repeat(maxi(0, ExpeditionManager.MAX_LIVES - manager.lives_left))
		_hearts_lbl.text = "AMBER HEARTS: %s%s (%d/%d)" % [full_h, empty_h, manager.lives_left, ExpeditionManager.MAX_LIVES]
	if is_instance_valid(_floor_lbl):
		_floor_lbl.text = "FLOOR %d / %d  •  LAIR: %s" % [
			manager.current_floor,
			ExpeditionManager.TOTAL_FLOORS,
			str(manager.target_legendary_meta.get("primary_type", "???")).to_upper(),
		]
	if is_instance_valid(_squad_lbl):
		var parts: Array[String] = []
		for i in range(manager.rental_squad.size()):
			var m: Dictionary = manager.rental_squad[i]
			var r_tag := ""
			if not str(m.get("held_item", "")).is_empty():
				r_tag = " [%s]" % str(m["held_item"]).replace("_", " ").left(6).to_upper()
			parts.append("[%d]%s %d/%d%s" % [
				i + 1,
				str(m.get("display_name", "?")).left(12),
				int(m.get("hp", 0)),
				int(m.get("max_hp", 1)),
				r_tag,
			])
		_squad_lbl.text = "  |  ".join(parts)

	_rebuild_node_buttons()
	if is_instance_valid(_graph_canvas):
		_graph_canvas.queue_redraw()

	if not manager.pending_utility_node.is_empty():
		_show_utility_panel(manager.pending_utility_node)
	else:
		if is_instance_valid(_utility_panel):
			_utility_panel.visible = false
		_wire_node_focus()


func choose_node(floor_num: int, node_idx: int) -> Dictionary:
	if manager == null or not manager.pending_utility_node.is_empty():
		return { "ok": false, "reason": "utility_pending" }
	var res: Dictionary = manager.select_map_node(floor_num, node_idx)
	if not bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel")
		return res
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, 1.15)
	node_battle_requested.emit(res["node"] as Dictionary, res["battle_context"] as Dictionary)
	return res


func trigger_utility_choice(utility_id: String, params: Dictionary = {}) -> Dictionary:
	if manager == null:
		return { "ok": false }
	var res: Dictionary = manager.apply_utility_node(utility_id, params)
	if bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("stat_up", 0.0, 1.15)
		_set_status(str(res.get("summary", "Utility applied!")), COLOR_EMERALD)
		if is_instance_valid(_utility_panel):
			_utility_panel.visible = false
		utility_resolved.emit(utility_id, res)
		refresh_map()
	return res


func abort_expedition() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	if GameState != null and GameState.is_expedition_run_active:
		GameState.restore_expedition_party_backup()
	if manager != null:
		manager.run_active = false
	expedition_aborted.emit()
	queue_free()


func get_node_canvas_pos(floor_num: int, node_idx: int, total_on_floor: int) -> Vector2:
	var w: float = 344.0
	var h: float = 128.0
	if is_instance_valid(_graph_canvas) and _graph_canvas.size.x > 40.0:
		w = _graph_canvas.size.x
		h = _graph_canvas.size.y
	var fx: float = lerpf(42.0, w - 46.0, float(floor_num - 1) / float(ExpeditionManager.TOTAL_FLOORS - 1))
	var fy: float = h * 0.5
	if total_on_floor == 2:
		fy = h * (0.28 if node_idx == 0 else 0.72)
	elif total_on_floor >= 3:
		fy = lerpf(24.0, h - 24.0, float(node_idx) / float(total_on_floor - 1))
	return Vector2(fx, fy)


func _rebuild_node_buttons() -> void:
	if not is_instance_valid(_graph_canvas) or manager == null:
		return
	for b in _node_buttons:
		if is_instance_valid(b):
			_graph_canvas.remove_child(b)
			b.queue_free()
	_node_buttons.clear()
	_node_button_meta.clear()

	var selectable := manager.get_selectable_node_indices()
	for f_idx in range(manager.map_nodes.size()):
		var fl_num: int = f_idx + 1
		var floor_arr: Array = manager.map_nodes[f_idx]
		for n_idx in range(floor_arr.size()):
			var node: Dictionary = floor_arr[n_idx] as Dictionary
			var pos: Vector2 = get_node_canvas_pos(fl_num, n_idx, floor_arr.size())
			var p_type: String = str(node.get("primary_type", "Normal"))
			var t_col: Color = TYPE_COLORS.get(p_type.to_lower(), COLOR_AMBER) as Color
			var is_sel: bool = (fl_num == manager.current_floor and selectable.has(n_idx))
			var visited: bool = bool(node.get("visited", false))

			var btn := Button.new()
			btn.name = "MapNode_F%d_%d" % [fl_num, n_idx]
			var bw := 70.0 if fl_num == 4 else 62.0
			var bh := 32.0 if fl_num == 4 else 28.0
			btn.position = pos - Vector2(bw * 0.5, bh * 0.5)
			btn.size = Vector2(bw, bh)
			btn.disabled = not is_sel
			var util_short := ""
			var uid: String = str(node.get("utility_id", ""))
			if not uid.is_empty() and ExpeditionManager.UTILITY_DEFS.has(uid):
				util_short = "\n" + str((ExpeditionManager.UTILITY_DEFS[uid] as Dictionary)["short"])
			if fl_num == 4:
				btn.text = "★ APEX LAIR\n[%s]" % p_type.to_upper()
			else:
				btn.text = "[%s]%s" % [p_type.to_upper(), util_short]

			var border := COLOR_AMBER if is_sel else (COLOR_EMERALD if visited else t_col.darkened(0.35))
			var bg := t_col.darkened(0.68) if is_sel else (Color(0.08, 0.16, 0.14) if visited else Color(0.07, 0.09, 0.13, 0.90))
			_style_button(btn, bg, border)
			var cf := fl_num
			var cn := n_idx
			btn.pressed.connect(func() -> void: choose_node(cf, cn))
			_graph_canvas.add_child(btn)
			_node_buttons.append(btn)
			_node_button_meta.append({ "floor": fl_num, "index": n_idx, "total": floor_arr.size(), "selectable": is_sel })


func _reposition_node_buttons() -> void:
	if not is_instance_valid(_graph_canvas):
		return
	for i in range(mini(_node_buttons.size(), _node_button_meta.size())):
		var btn: Button = _node_buttons[i]
		if not is_instance_valid(btn):
			continue
		var meta: Dictionary = _node_button_meta[i]
		var fl_num: int = int(meta.get("floor", 1))
		var n_idx: int = int(meta.get("index", 0))
		var tot: int = int(meta.get("total", 1))
		var pos: Vector2 = get_node_canvas_pos(fl_num, n_idx, tot)
		btn.position = pos - btn.size * 0.5
	_graph_canvas.queue_redraw()


func _wire_node_focus() -> void:
	var active_btns: Array[Control] = []
	for i in range(_node_buttons.size()):
		if bool(_node_button_meta[i].get("selectable", false)):
			active_btns.append(_node_buttons[i])
	UIFocusHelper.ensure_focus_mode_all(active_btns)
	UIFocusHelper.wire_vertical_list(active_btns, true)
	UIFocusHelper.focus_first_valid(active_btns, 0)


func _show_utility_panel(offer: Dictionary) -> void:
	if not is_instance_valid(_utility_panel) or not is_instance_valid(_utility_vbox):
		return
	for ch in _utility_vbox.get_children():
		_utility_vbox.remove_child(ch)
		ch.queue_free()

	var uid: String = str(offer.get("id", "field_medic"))
	var accent: Color = offer.get("color", COLOR_CYAN) as Color
	_utility_panel.add_theme_stylebox_override("panel", _make_box(COLOR_OBSIDIAN, accent, 2, 7))
	_utility_panel.visible = true

	var title := Label.new()
	title.text = "UTILITY STOP: %s" % str(offer.get("name", uid.to_upper()))
	_style_label(title, 8, accent)
	_utility_vbox.add_child(title)

	var desc := Label.new()
	desc.text = str(offer.get("desc", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(desc, 6, Color(0.86, 0.92, 0.98))
	_utility_vbox.add_child(desc)

	var focus_btns: Array[Control] = []
	match uid:
		"field_medic":
			var b := Button.new()
			b.text = "RESTORE +50% HP TO ALL 3 RENTALS"
			b.custom_minimum_size = Vector2(0.0, 20.0)
			_style_button(b, Color(0.10, 0.24, 0.16), COLOR_EMERALD)
			b.pressed.connect(func() -> void: trigger_utility_choice("field_medic"))
			_utility_vbox.add_child(b)
			focus_btns.append(b)

		"relic_scavenger":
			var choices: Array = offer.get("relic_choices", ["focus_sash", "leftovers", "life_orb"])
			_selected_relic_id = str(choices[0])
			var r_row := HBoxContainer.new()
			r_row.add_theme_constant_override("separation", 4)
			_utility_vbox.add_child(r_row)
			for rid in choices:
				var rb := Button.new()
				rb.text = str(rid).replace("_", " ").to_upper()
				rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_style_button(rb, COLOR_CARD, COLOR_AMBER)
				var cr := str(rid)
				rb.pressed.connect(func() -> void:
					_selected_relic_id = cr
					_set_status("Selected %s — pick a rental slot below!" % cr.replace("_", " ").to_upper(), COLOR_AMBER)
				)
				r_row.add_child(rb)
				focus_btns.append(rb)
			var s_row := HBoxContainer.new()
			s_row.add_theme_constant_override("separation", 4)
			_utility_vbox.add_child(s_row)
			for si in range(manager.rental_squad.size()):
				var sb := Button.new()
				sb.text = "EQUIP SLOT %d" % (si + 1)
				sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_style_button(sb, Color(0.10, 0.20, 0.26), COLOR_CYAN)
				var csi := si
				sb.pressed.connect(func() -> void: trigger_utility_choice("relic_scavenger", { "relic_id": _selected_relic_id, "slot_idx": csi }))
				s_row.add_child(sb)
				focus_btns.append(sb)

		"rogue_scientist":
			var s_row := HBoxContainer.new()
			s_row.add_theme_constant_override("separation", 4)
			_utility_vbox.add_child(s_row)
			for si in range(manager.rental_squad.size()):
				var sb := Button.new()
				sb.text = "SWAP SLOT %d" % (si + 1)
				sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_style_button(sb, Color(0.18, 0.12, 0.28), accent)
				var csi := si
				sb.pressed.connect(func() -> void: trigger_utility_choice("rogue_scientist", { "slot_idx": csi }))
				s_row.add_child(sb)
				focus_btns.append(sb)

		"amber_splicer":
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			_utility_vbox.add_child(row)
			var pairs: Array[Array] = [[0, 1], [1, 2], [0, 2]]
			for pr in pairs:
				var h_i: int = int(pr[0])
				var b_i: int = int(pr[1])
				var fb := Button.new()
				fb.text = "FUSE SLOT %d + %d" % [h_i + 1, b_i + 1]
				fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_style_button(fb, Color(0.08, 0.20, 0.28), COLOR_CYAN)
				fb.pressed.connect(func() -> void: trigger_utility_choice("amber_splicer", { "head_slot": h_i, "body_slot": b_i }))
				row.add_child(fb)
				focus_btns.append(fb)

	var skip_btn := Button.new()
	skip_btn.text = "SKIP UTILITY STOP"
	skip_btn.custom_minimum_size = Vector2(0.0, 16.0)
	MesozoicUIStyle.style_bronze_button(skip_btn, pixel_font, 6, false, true)
	skip_btn.pressed.connect(func() -> void:
		manager.pending_utility_node.clear()
		_utility_panel.visible = false
		refresh_map()
	)
	_utility_vbox.add_child(skip_btn)
	focus_btns.append(skip_btn)

	UIFocusHelper.ensure_focus_mode_all(focus_btns)
	UIFocusHelper.wire_vertical_list(focus_btns, true)
	UIFocusHelper.focus_first_valid(focus_btns, 0)


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "ExpeditionMapRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.82)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "ExpeditionMapPanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(368.0, 226.0)
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	_floor_lbl = Label.new()
	_floor_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_floor_lbl, 8, COLOR_AMBER)
	hdr.add_child(_floor_lbl)

	_hearts_lbl = Label.new()
	_hearts_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_hearts_lbl, 7, Color("#F5EFE6"))
	hdr.add_child(_hearts_lbl)

	# Procedural 4-Floor Branching Map Canvas
	_graph_canvas = _ExpeditionGraphCanvas.new()
	_graph_canvas.owner_map = self
	_graph_canvas.custom_minimum_size = Vector2(352.0, 128.0)
	_graph_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph_canvas.resized.connect(_reposition_node_buttons)
	vbox.add_child(_graph_canvas)

	# Carryover Solo Squad Strip
	var squad_bar := PanelContainer.new()
	squad_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 3, Color("#8C6239")))
	vbox.add_child(squad_bar)

	_squad_lbl = Label.new()
	_squad_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_squad_lbl, 6, COLOR_EMERALD)
	squad_bar.add_child(_squad_lbl)

	# Footer & Status
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vbox.add_child(foot)

	var p_go := InputPromptPill.new()
	p_go.configure("ui_accept", "ENTER NODE", COLOR_AMBER, "ENTER", "A", true, pixel_font)
	foot.add_child(p_go)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_lbl.text = "Select a glowing path toward the Floor 4 Apex Lair."
	_style_label(_status_lbl, 6, Color("#E5D6B8"))
	foot.add_child(_status_lbl)

	# Utility Side-Node Modal Overlay
	var u_center := CenterContainer.new()
	u_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	u_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(u_center)

	_utility_panel = PanelContainer.new()
	_utility_panel.name = "UtilitySideNodePanel"
	_utility_panel.custom_minimum_size = Vector2(284.0, 118.0)
	_utility_panel.visible = false
	u_center.add_child(_utility_panel)

	_utility_vbox = VBoxContainer.new()
	_utility_vbox.add_theme_constant_override("separation", 5)
	_utility_panel.add_child(_utility_vbox)


func _style_label(lbl: Label, size: int, col: Color) -> void:
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_size_override("font_size", 5)
	btn.add_theme_color_override("font_color", Color.WHITE)
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box(bg, border, 1, 2))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.14), COLOR_AMBER, 2, 2))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.18), COLOR_CYAN, 2, 2))
	btn.add_theme_stylebox_override("disabled", _make_box(Color(0.06, 0.08, 0.11, 0.78), border.darkened(0.45), 1, 2))


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb


class _ExpeditionGraphCanvas extends Control:
	var owner_map: ExpeditionMapPopup = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		if owner_map == null or owner_map.manager == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("#111218"))
		draw_rect(Rect2(Vector2.ZERO, size), Color("#8C6239"), false, 1.0)

		var map_data: Array[Array] = owner_map.manager.map_nodes
		for f_idx in range(map_data.size() - 1):
			var floor_a: Array = map_data[f_idx]
			var floor_b: Array = map_data[f_idx + 1]
			for i in range(floor_a.size()):
				var node_a: Dictionary = floor_a[i] as Dictionary
				var pos_a: Vector2 = owner_map.get_node_canvas_pos(f_idx + 1, i, floor_a.size())
				var is_active_branch: bool = bool(node_a.get("visited", false)) and (f_idx + 2 == owner_map.manager.current_floor)
				for ni in node_a.get("next_indices", []):
					var j: int = int(ni)
					if j >= 0 and j < floor_b.size():
						var pos_b: Vector2 = owner_map.get_node_canvas_pos(f_idx + 2, j, floor_b.size())
						var line_col := Color("#F4A236") if is_active_branch else Color(0.68, 0.50, 0.30, 0.48)
						draw_line(pos_a, pos_b, line_col, 2.0 if is_active_branch else 1.2)
