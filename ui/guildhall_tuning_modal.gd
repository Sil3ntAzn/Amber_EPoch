class_name GuildhallTuningModal
extends CanvasLayer

## Sparkcrag Guildhall Competitive Tuning & Linking Cord Modal
## (res://ui/guildhall_tuning_modal.gd).
## Carved aged-bronze 9-slice UI (TEXTURE_FILTER_NEAREST, ZERO StyleBoxFlat).

signal closed
signal tuning_applied(item_id: String, party_idx: int)

var selected_party_idx: int = 0
var _wallet_lbl: Label = null
var _party_box: VBoxContainer = null
var _items_box: VBoxContainer = null
var _status_lbl: Label = null
var _close_btn: Button = null
var _party_btns: Array[Button] = []
var _party_btn_by_idx: Dictionary = {}
var _item_btns: Array[Button] = []
var _focus_items_next: bool = false


func _init() -> void:
	layer = 86
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	_build_ui()
	_refresh_view()


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)


func _unhandled_input(event: InputEvent) -> void:
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		close_modal()


func close_modal() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var tfnt := MesozoicUIStyle.get_title_font()

	var root := Control.new()
	root.name = "GuildhallTuningModalRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.03, 0.03, 0.05, 0.72)
	root.add_child(scrim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(354, 212)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var hdr := PanelContainer.new()
	hdr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(hdr)

	var hhb := HBoxContainer.new()
	hhb.add_theme_constant_override("separation", 6)
	hdr.add_child(hhb)

	var title := Label.new()
	title.text = "GUILDHALL · TUNING & LINKING CORDS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", tfnt)
	title.add_theme_font_size_override("font_size", 6)
	title.add_theme_color_override("font_color", Color("#FFE28A"))
	hhb.add_child(title)

	_wallet_lbl = Label.new()
	_wallet_lbl.add_theme_font_override("font", fnt)
	_wallet_lbl.add_theme_font_size_override("font_size", 5)
	_wallet_lbl.add_theme_color_override("font_color", Color("#63E2FF"))
	hhb.add_child(_wallet_lbl)

	_close_btn = Button.new()
	_close_btn.text = "ESC"
	MesozoicUIStyle.style_bronze_button(_close_btn, fnt, 5, false, true)
	_close_btn.pressed.connect(close_modal)
	hhb.add_child(_close_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	vb.add_child(body)

	var left_tray := PanelContainer.new()
	left_tray.custom_minimum_size = Vector2(118, 0)
	left_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(left_tray)

	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(l_scroll)
	left_tray.add_child(l_scroll)

	var l_pad := MarginContainer.new()
	l_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_pad.add_theme_constant_override("margin_right", 4)
	l_scroll.add_child(l_pad)

	_party_box = VBoxContainer.new()
	_party_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_box.add_theme_constant_override("separation", 3)
	l_pad.add_child(_party_box)

	var right_tray := PanelContainer.new()
	right_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(right_tray)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(r_scroll)
	right_tray.add_child(r_scroll)

	var r_pad := MarginContainer.new()
	r_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_pad.add_theme_constant_override("margin_right", 4)
	r_scroll.add_child(r_pad)

	_items_box = VBoxContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("separation", 3)
	r_pad.add_child(_items_box)

	_status_lbl = Label.new()
	_status_lbl.text = "Select a party member, then apply a Linking Cord, Mint, Ability Patch, or Bottle Cap."
	_status_lbl.add_theme_font_override("font", fnt)
	_status_lbl.add_theme_font_size_override("font_size", 5)
	_status_lbl.add_theme_color_override("font_color", Color("#D8CEB6"))
	vb.add_child(_status_lbl)


func _refresh_view() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var money: int = GameState.currency if GameState != null else 0
	var bp: int = GameState.battle_points if GameState != null else 0
	_wallet_lbl.text = "₽%d | %d BP" % [money, bp]

	for ch in _party_box.get_children():
		ch.queue_free()
	for ch in _items_box.get_children():
		ch.queue_free()
	_party_btns.clear()
	_party_btn_by_idx.clear()
	_item_btns.clear()

	if GameState == null or GameState.party.is_empty():
		var emp := Label.new()
		emp.text = "No party members."
		emp.add_theme_font_override("font", fnt)
		emp.add_theme_font_size_override("font_size", 5)
		_party_box.add_child(emp)
		if is_instance_valid(_close_btn):
			_close_btn.call_deferred("grab_focus")
		return

	selected_party_idx = clampi(selected_party_idx, 0, GameState.party.size() - 1)
	if bool((GameState.party[selected_party_idx] as Dictionary).get("is_egg", false)):
		for fi in range(GameState.party.size()):
			if not bool((GameState.party[fi] as Dictionary).get("is_egg", false)):
				selected_party_idx = fi
				break
	for i in range(GameState.party.size()):
		var mon: Dictionary = GameState.party[i]
		var is_egg := bool(mon.get("is_egg", false))
		var dname := "FOSSIL EGG" if is_egg else str(mon.get("display_name", str(mon.get("species_id", "???")).capitalize()))
		var btn := Button.new()
		btn.text = "FOSSIL EGG" if is_egg else ("%s Lv.%d" % [dname.left(10), int(mon.get("level", 1))])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = is_egg
		MesozoicUIStyle.style_bronze_button(btn, fnt, 5, (i == selected_party_idx) and not is_egg)
		var idx_copy := i
		btn.pressed.connect(func() -> void:
			selected_party_idx = idx_copy
			_focus_items_next = true
			_refresh_view()
		)
		_party_box.add_child(btn)
		if not is_egg:
			_party_btns.append(btn)
			_party_btn_by_idx[i] = btn

	for raw_id in GuildhallTuningShop.SHOP_CATALOG.keys():
		var iid := str(raw_id)
		var entry: Dictionary = GuildhallTuningShop.SHOP_CATALOG[iid]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_items_box.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s — %s" % [str(entry["name"]), str(entry["desc"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_override("font", fnt)
		lbl.add_theme_font_size_override("font_size", 5)
		lbl.add_theme_color_override("font_color", Color("#F2E8D0"))
		row.add_child(lbl)

		var cost := int(entry["cost"])
		var cost_lbl := ("%d BP" % cost) if str(entry["currency"]) == "bp" else ("₽%d" % cost)
		var btn := Button.new()
		btn.text = cost_lbl
		MesozoicUIStyle.style_bronze_button(btn, fnt, 5, GuildhallTuningShop.can_afford(iid))
		var iid_copy := iid
		btn.pressed.connect(func() -> void:
			_focus_items_next = true
			_on_buy_and_apply(iid_copy)
		)
		row.add_child(btn)
		_item_btns.append(btn)

	UIFocusHelper.ensure_focus_mode_all(_party_btns)
	UIFocusHelper.ensure_focus_mode_all(_item_btns)
	UIFocusHelper.wire_vertical_list(_party_btns, true)
	UIFocusHelper.wire_vertical_list(_item_btns, true)
	var sel_party_btn: Button = _party_btn_by_idx.get(selected_party_idx, null) as Button
	if not is_instance_valid(sel_party_btn) and not _party_btns.is_empty():
		sel_party_btn = _party_btns[0]
	if is_instance_valid(sel_party_btn) and not _item_btns.is_empty():
		for pb in _party_btns:
			pb.focus_neighbor_right = _item_btns[0].get_path()
		for ib in _item_btns:
			ib.focus_neighbor_left = sel_party_btn.get_path()
	if is_instance_valid(_close_btn) and not _party_btns.is_empty():
		_close_btn.focus_neighbor_bottom = _party_btns[0].get_path()
	var focus_target: Control = null
	if _focus_items_next and not _item_btns.is_empty():
		focus_target = _item_btns[0]
	elif is_instance_valid(sel_party_btn):
		focus_target = sel_party_btn
	elif is_instance_valid(_close_btn):
		focus_target = _close_btn
	_focus_items_next = false
	if is_instance_valid(focus_target):
		focus_target.call_deferred("grab_focus")


func _on_buy_and_apply(item_id: String) -> void:
	if GameState == null or selected_party_idx < 0 or selected_party_idx >= GameState.party.size() or bool((GameState.party[selected_party_idx] as Dictionary).get("is_egg", false)):
		_status_lbl.text = "Cannot apply tuning items to an unhatched Fossil Egg!"
		return
	if GuildhallTuningShop.purchase_and_apply(item_id, selected_party_idx):
		tuning_applied.emit(item_id, selected_party_idx)
		_status_lbl.text = "Applied %s cleanly!" % str(GuildhallTuningShop.SHOP_CATALOG[item_id]["name"])
		_refresh_view()
	else:
		_status_lbl.text = "Could not apply %s to the selected party member." % str(GuildhallTuningShop.SHOP_CATALOG[item_id]["name"])
