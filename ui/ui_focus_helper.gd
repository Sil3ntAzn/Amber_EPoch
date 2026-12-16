class_name UIFocusHelper
extends RefCounted

## Reusable Gen 5 Keyboard & Gamepad UI Focus Wiring Utility (res://ui/ui_focus_helper.gd).
## Wires clean explicit focus_neighbor_* paths across vertical lists, horizontal rows,
## 2D grids (e.g., Amber Flip 5x5 grid), and tab-bar + list layouts so keyboard arrows
## and gamepad D-pad/left-stick navigation never drops or traps focus.


static func ensure_focus_mode_all(controls: Array) -> void:
	for raw in controls:
		if raw is Control and is_instance_valid(raw):
			(raw as Control).focus_mode = Control.FOCUS_ALL


static func get_focusable_controls(controls: Array) -> Array[Control]:
	var result: Array[Control] = []
	for raw in controls:
		if not (raw is Control) or not is_instance_valid(raw):
			continue
		var c := raw as Control
		if not c.visible:
			continue
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		if c.focus_mode == Control.FOCUS_NONE:
			continue
		result.append(c)
	return result


static func focus_first_valid(controls: Array, preferred_index: int = 0) -> Control:
	var valid := get_focusable_controls(controls)
	if valid.is_empty():
		return null
	var idx: int = clampi(preferred_index, 0, valid.size() - 1)
	var target: Control = valid[idx]
	target.grab_focus()
	return target


static func wire_vertical_list(controls: Array, wrap: bool = true) -> void:
	var valid := get_focusable_controls(controls)
	var count := valid.size()
	if count == 0:
		return
	for i in range(count):
		var c := valid[i]
		if count == 1:
			c.focus_neighbor_top = c.get_path() if wrap else NodePath()
			c.focus_neighbor_bottom = c.get_path() if wrap else NodePath()
			continue
		var prev_idx := (i - 1 + count) % count if wrap else maxi(0, i - 1)
		var next_idx := (i + 1) % count if wrap else mini(count - 1, i + 1)
		c.focus_neighbor_top = valid[prev_idx].get_path()
		c.focus_neighbor_bottom = valid[next_idx].get_path()
		c.focus_previous = valid[prev_idx].get_path()
		c.focus_next = valid[next_idx].get_path()


static func wire_horizontal_row(controls: Array, wrap: bool = true) -> void:
	var valid := get_focusable_controls(controls)
	var count := valid.size()
	if count == 0:
		return
	for i in range(count):
		var c := valid[i]
		if count == 1:
			c.focus_neighbor_left = c.get_path() if wrap else NodePath()
			c.focus_neighbor_right = c.get_path() if wrap else NodePath()
			continue
		var prev_idx := (i - 1 + count) % count if wrap else maxi(0, i - 1)
		var next_idx := (i + 1) % count if wrap else mini(count - 1, i + 1)
		c.focus_neighbor_left = valid[prev_idx].get_path()
		c.focus_neighbor_right = valid[next_idx].get_path()
		c.focus_previous = valid[prev_idx].get_path()
		c.focus_next = valid[next_idx].get_path()


static func wire_grid(controls: Array, cols: int, wrap: bool = true) -> void:
	if cols <= 0 or controls.is_empty():
		return
	var total := controls.size()
	var rows := int(ceil(float(total) / float(cols)))
	for idx in range(total):
		var raw: Variant = controls[idx]
		if not (raw is Control) or not is_instance_valid(raw):
			continue
		var c := raw as Control
		var r := idx / cols
		var col := idx % cols

		var left_c := _find_grid_neighbor(controls, r, col, 0, -1, rows, cols, wrap)
		var right_c := _find_grid_neighbor(controls, r, col, 0, 1, rows, cols, wrap)
		var up_c := _find_grid_neighbor(controls, r, col, -1, 0, rows, cols, wrap)
		var down_c := _find_grid_neighbor(controls, r, col, 1, 0, rows, cols, wrap)

		if left_c != null:
			c.focus_neighbor_left = left_c.get_path()
		if right_c != null:
			c.focus_neighbor_right = right_c.get_path()
		if up_c != null:
			c.focus_neighbor_top = up_c.get_path()
		if down_c != null:
			c.focus_neighbor_bottom = down_c.get_path()


static func wire_tab_bar_to_list(
	tabs: Array,
	items: Array,
	footer_buttons: Array = [],
	wrap_tabs: bool = true,
	wrap_items: bool = false
) -> void:
	wire_horizontal_row(tabs, wrap_tabs)
	wire_vertical_list(items, wrap_items)
	if not footer_buttons.is_empty():
		wire_horizontal_row(footer_buttons, true)

	var valid_tabs := get_focusable_controls(tabs)
	var valid_items := get_focusable_controls(items)
	var valid_footer := get_focusable_controls(footer_buttons)

	if not valid_tabs.is_empty() and not valid_items.is_empty():
		var first_item := valid_items[0]
		for t in valid_tabs:
			t.focus_neighbor_bottom = first_item.get_path()
		first_item.focus_neighbor_top = valid_tabs[0].get_path()

	if not valid_items.is_empty() and not valid_footer.is_empty():
		var last_item := valid_items[valid_items.size() - 1]
		var first_footer := valid_footer[0]
		last_item.focus_neighbor_bottom = first_footer.get_path()
		for fb in valid_footer:
			fb.focus_neighbor_top = last_item.get_path()
	elif not valid_tabs.is_empty() and not valid_footer.is_empty():
		for t in valid_tabs:
			t.focus_neighbor_bottom = valid_footer[0].get_path()
		for fb in valid_footer:
			fb.focus_neighbor_top = valid_tabs[0].get_path()


static func _find_grid_neighbor(
	controls: Array,
	row: int,
	col: int,
	dr: int,
	dc: int,
	rows: int,
	cols: int,
	wrap: bool
) -> Control:
	var max_steps := rows if dr != 0 else cols
	var cur_r := row
	var cur_c := col
	for _step in range(max_steps):
		cur_r += dr
		cur_c += dc
		if wrap:
			cur_r = (cur_r + rows) % rows
			cur_c = (cur_c + cols) % cols
		else:
			if cur_r < 0 or cur_r >= rows or cur_c < 0 or cur_c >= cols:
				return null
		var n_idx := cur_r * cols + cur_c
		if n_idx < 0 or n_idx >= controls.size():
			continue
		var candidate: Variant = controls[n_idx]
		if candidate is Control and is_instance_valid(candidate):
			var ctrl := candidate as Control
			if ctrl.visible and ctrl.focus_mode != Control.FOCUS_NONE:
				if not (ctrl is BaseButton and (ctrl as BaseButton).disabled):
					return ctrl
	return null
