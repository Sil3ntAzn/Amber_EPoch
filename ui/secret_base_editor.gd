class_name SecretBaseEditor
extends CanvasLayer

## Obsidian & Hammered-Gold Grid Decoration Editor for Player Secret Bases.
## Lets players arrange furniture, plushies, glowing amber lamps, sparring mats,
## fossil pedestals, Trophy plaques, and rest in their Camp Bed for free healing!

signal editor_closed

@export var pixel_font: Font

const TILE_PX: int = 18

var _selected_item_id: String = "amber_lamp"
var _grid_canvas: _SecretBaseGridCanvas = null
var _palette_list: VBoxContainer = null
var _status_lbl: Label = null
var _title_lbl: Label = null
var _bed_btn: Button = null
var _done_btn: Button = null
var _palette_btns: Array[Button] = []


func _ready() -> void:
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 72
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	SecretBaseManager.sync_trophy_plaques(false)
	_build_ui()
	_refresh_palette()


func _unhandled_input(event: InputEvent) -> void:
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		close_editor()


func close_editor() -> void:
	editor_closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.06, 0.08, 0.88)
	root.add_child(bg)

	var frame := PanelContainer.new()
	frame.position = Vector2(10.0, 8.0)
	frame.size = Vector2(364.0, 224.0)
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(9, 8, true))
	root.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	frame.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vb.add_child(hdr)

	_title_lbl = Label.new()
	var site_id := SecretBaseManager.get_claimed_site_id()
	var site_name := str((SecretBaseManager.SECRET_BASE_SITES.get(site_id, {}) as Dictionary).get("display_name", "SECRET BASE EDITOR"))
	_title_lbl.text = "SECRET BASE  •  %s" % site_name.to_upper()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_title_lbl, 7, Color("#F4A236"))
	hdr.add_child(_title_lbl)

	_bed_btn = Button.new()
	_bed_btn.text = "REST IN BED (HEAL)"
	MesozoicUIStyle.style_bronze_button(_bed_btn, pixel_font, 6, false)
	_bed_btn.pressed.connect(_on_rest_in_bed)
	hdr.add_child(_bed_btn)

	_done_btn = Button.new()
	_done_btn.text = "DONE"
	MesozoicUIStyle.style_bronze_button(_done_btn, pixel_font, 6, true)
	_done_btn.pressed.connect(close_editor)
	hdr.add_child(_done_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	vb.add_child(body)

	var grid_panel := PanelContainer.new()
	grid_panel.custom_minimum_size = Vector2(SecretBaseManager.GRID_W * TILE_PX + 10, SecretBaseManager.GRID_H * TILE_PX + 10)
	grid_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 5, Color("#8C6239")))
	body.add_child(grid_panel)

	_grid_canvas = _SecretBaseGridCanvas.new()
	_grid_canvas.owner_editor = self
	_grid_canvas.focus_mode = Control.FOCUS_ALL
	_grid_canvas.custom_minimum_size = Vector2(SecretBaseManager.GRID_W * TILE_PX, SecretBaseManager.GRID_H * TILE_PX)
	_grid_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	grid_panel.add_child(_grid_canvas)

	var side_tray := PanelContainer.new()
	side_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 4, Color("#6E5030")))
	body.add_child(side_tray)

	var side_scroll := ScrollContainer.new()
	side_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(side_scroll)
	side_tray.add_child(side_scroll)

	var palette_pad := MarginContainer.new()
	palette_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	palette_pad.add_theme_constant_override("margin_right", 5)
	side_scroll.add_child(palette_pad)

	_palette_list = VBoxContainer.new()
	_palette_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_palette_list.add_theme_constant_override("separation", 2)
	palette_pad.add_child(_palette_list)

	_status_lbl = Label.new()
	_status_lbl.text = "Left-Click Grid: Place Item  |  Right-Click Grid: Pick Up  |  Camp Bed heals party free!"
	_style_label(_status_lbl, 5, HD2DMenuIcons.COL_MUTED_TEXT)
	vb.add_child(_status_lbl)


func _refresh_palette(keep_grid_focus: bool = false) -> void:
	if not is_instance_valid(_palette_list):
		return
	for ch in _palette_list.get_children():
		ch.queue_free()
	_palette_btns.clear()
	var data: Dictionary = GameState.secret_base_data
	var owned: Dictionary = data.get("owned_decorations", {}) as Dictionary
	var sel_idx: int = 0
	var b_idx: int = 0
	for item_id in SecretBaseManager.DECORATION_CATALOG.keys():
		var total_owned: int = int(owned.get(item_id, 0))
		if total_owned <= 0:
			continue
		var avail: int = SecretBaseManager.get_available_count(str(item_id))
		var meta: Dictionary = SecretBaseManager.DECORATION_CATALOG[item_id] as Dictionary
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s (%d/%d)" % [str(meta.get("display_name", item_id)), avail, total_owned]
		MesozoicUIStyle.style_bronze_button(btn, pixel_font, 6, str(item_id) == _selected_item_id)
		var captured_id: String = str(item_id)
		btn.pressed.connect(func() -> void:
			_selected_item_id = captured_id
			_status_lbl.text = str(meta.get("description", ""))
			_refresh_palette(false)
		)
		_palette_list.add_child(btn)
		_palette_btns.append(btn)
		if captured_id == _selected_item_id:
			sel_idx = b_idx
		b_idx += 1

	var hdr_btns: Array = []
	if is_instance_valid(_bed_btn):
		hdr_btns.append(_bed_btn)
	if is_instance_valid(_done_btn):
		hdr_btns.append(_done_btn)
	UIFocusHelper.ensure_focus_mode_all(hdr_btns)
	UIFocusHelper.wire_horizontal_row(hdr_btns, true)
	UIFocusHelper.ensure_focus_mode_all(_palette_btns)
	UIFocusHelper.wire_vertical_list(_palette_btns, false)

	if is_instance_valid(_grid_canvas):
		if is_instance_valid(_bed_btn):
			_grid_canvas.focus_neighbor_top = _bed_btn.get_path()
		if not _palette_btns.is_empty():
			_grid_canvas.focus_neighbor_right = _palette_btns[clampi(sel_idx, 0, _palette_btns.size() - 1)].get_path()
			for pb in _palette_btns:
				pb.focus_neighbor_left = _grid_canvas.get_path()
			_palette_btns[0].focus_neighbor_top = _done_btn.get_path() if is_instance_valid(_done_btn) else _bed_btn.get_path()
			for hb in hdr_btns:
				if hb is Control:
					(hb as Control).focus_neighbor_bottom = _palette_btns[0].get_path()
		else:
			for hb in hdr_btns:
				if hb is Control:
					(hb as Control).focus_neighbor_bottom = _grid_canvas.get_path()
		_grid_canvas.queue_redraw()

	if keep_grid_focus and is_instance_valid(_grid_canvas):
		_grid_canvas.call_deferred("grab_focus")
	elif not _palette_btns.is_empty():
		_palette_btns[clampi(sel_idx, 0, _palette_btns.size() - 1)].call_deferred("grab_focus")
	elif is_instance_valid(_bed_btn):
		_bed_btn.call_deferred("grab_focus")


func _on_grid_clicked(tile: Vector2i, right_click: bool, from_gamepad: bool = false) -> void:
	if right_click:
		var rem := SecretBaseManager.remove_decoration(tile, false)
		if bool(rem.get("ok", false)):
			_status_lbl.text = "Picked up %s." % str(rem.get("removed_item_id", "")).replace("_", " ").capitalize()
			_refresh_palette(from_gamepad)
	else:
		var res := SecretBaseManager.place_decoration(_selected_item_id, tile, false)
		if bool(res.get("ok", false)):
			_status_lbl.text = "Placed %s at (%d, %d)!" % [_selected_item_id.replace("_", " ").capitalize(), tile.x, tile.y]
			_refresh_palette(from_gamepad)
		else:
			_status_lbl.text = "Cannot place here (%s)." % str(res.get("reason", "blocked"))


func _on_rest_in_bed() -> void:
	var res := SecretBaseManager.use_camp_bed(false)
	_status_lbl.text = str(res.get("message", "Place a Camp Bed first to rest here!"))


func _style_label(lbl: Label, px_size: int, col: Color) -> void:
	lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", px_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.96))
	lbl.add_theme_constant_override("outline_size", 2)


class _SecretBaseGridCanvas extends Control:
	var owner_editor: SecretBaseEditor = null
	var cursor_tile: Vector2i = Vector2i(3, 2)

	func _ready() -> void:
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _gui_input(event: InputEvent) -> void:
		if owner_editor == null:
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
				var tx: int = int(floor(mb.position.x / float(SecretBaseEditor.TILE_PX)))
				var ty: int = int(floor(mb.position.y / float(SecretBaseEditor.TILE_PX)))
				if tx >= 0 and tx < SecretBaseManager.GRID_W and ty >= 0 and ty < SecretBaseManager.GRID_H:
					cursor_tile = Vector2i(tx, ty)
					owner_editor._on_grid_clicked(cursor_tile, mb.button_index == MOUSE_BUTTON_RIGHT, false)
			return
		if event.is_action_pressed("ui_left"):
			cursor_tile.x = maxi(0, cursor_tile.x - 1)
			queue_redraw()
			accept_event()
		elif event.is_action_pressed("ui_right"):
			if cursor_tile.x < SecretBaseManager.GRID_W - 1:
				cursor_tile.x += 1
				queue_redraw()
				accept_event()
		elif event.is_action_pressed("ui_up"):
			if cursor_tile.y > 0:
				cursor_tile.y -= 1
				queue_redraw()
				accept_event()
		elif event.is_action_pressed("ui_down"):
			cursor_tile.y = mini(SecretBaseManager.GRID_H - 1, cursor_tile.y + 1)
			queue_redraw()
			accept_event()
		elif event.is_action_pressed("ui_accept"):
			owner_editor._on_grid_clicked(cursor_tile, false, true)
			accept_event()
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_X:
			owner_editor._on_grid_clicked(cursor_tile, true, true)
			accept_event()

	func _draw() -> void:
		var site_id := SecretBaseManager.get_claimed_site_id()
		var site_meta: Dictionary = SecretBaseManager.SECRET_BASE_SITES.get(site_id, {}) as Dictionary
		var floor_col: Color = site_meta.get("floor_color", Color("#4A3B2B")) as Color
		var tile := float(SecretBaseEditor.TILE_PX)

		for y in range(SecretBaseManager.GRID_H):
			for x in range(SecretBaseManager.GRID_W):
				var c := floor_col.lightened(0.05) if ((x + y) % 2 == 0) else floor_col.darkened(0.05)
				var r := Rect2(float(x) * tile, float(y) * tile, tile - 1.0, tile - 1.0)
				draw_rect(r, c)
				draw_line(r.position, Vector2(r.end.x, r.position.y), c.lightened(0.12), 1.0)
				draw_line(Vector2(r.position.x, r.end.y - 1.0), Vector2(r.end.x, r.end.y - 1.0), c.darkened(0.22), 1.0)

		var placed: Array = GameState.secret_base_data.get("placed_items", []) as Array
		for raw_p in placed:
			if not (raw_p is Dictionary):
				continue
			var p: Dictionary = raw_p as Dictionary
			var item_id := str(p.get("item_id", ""))
			var meta: Dictionary = SecretBaseManager.DECORATION_CATALOG.get(item_id, {}) as Dictionary
			var sz: Vector2i = meta.get("size", Vector2i.ONE) as Vector2i
			var rect := Rect2(
				float(int(p.get("x", 0))) * tile + 1.0,
				float(int(p.get("y", 0))) * tile + 1.0,
				float(sz.x) * tile - 3.0,
				float(sz.y) * tile - 3.0
			)
			var col: Color = meta.get("color", Color("#C89B4B")) as Color
			var acc: Color = meta.get("accent", Color("#FFF0B0")) as Color
			draw_rect(rect, col)
			draw_rect(rect, acc, false, 1.0)
			if item_id == "amber_lamp":
				draw_circle(rect.get_center(), 5.0, Color(1.0, 0.85, 0.35, 0.35))

		if has_focus():
			var cur_rect := Rect2(float(cursor_tile.x) * tile, float(cursor_tile.y) * tile, tile - 1.0, tile - 1.0)
			draw_rect(cur_rect, Color("#FFD86B"), false, 2.0)
