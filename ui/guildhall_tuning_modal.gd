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


func _init() -> void:
	layer = 86
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_refresh_view()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_modal()


func close_modal() -> void:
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

	var close_btn := Button.new()
	close_btn.text = "ESC"
	MesozoicUIStyle.style_bronze_button(close_btn, fnt, 5, false, true)
	close_btn.pressed.connect(close_modal)
	hhb.add_child(close_btn)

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
	left_tray.add_child(l_scroll)

	_party_box = VBoxContainer.new()
	_party_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_box.add_theme_constant_override("separation", 3)
	l_scroll.add_child(_party_box)

	var right_tray := PanelContainer.new()
	right_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(right_tray)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_tray.add_child(r_scroll)

	_items_box = VBoxContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("separation", 3)
	r_scroll.add_child(_items_box)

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

	if GameState == null or GameState.party.is_empty():
		var emp := Label.new()
		emp.text = "No party members."
		emp.add_theme_font_override("font", fnt)
		emp.add_theme_font_size_override("font_size", 5)
		_party_box.add_child(emp)
		return

	selected_party_idx = clampi(selected_party_idx, 0, GameState.party.size() - 1)
	for i in range(GameState.party.size()):
		var mon: Dictionary = GameState.party[i]
		var dname := str(mon.get("display_name", str(mon.get("species_id", "???")).capitalize()))
		var btn := Button.new()
		btn.text = "%s Lv.%d" % [dname.left(10), int(mon.get("level", 1))]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		MesozoicUIStyle.style_bronze_button(btn, fnt, 5, i == selected_party_idx)
		var idx_copy := i
		btn.pressed.connect(func() -> void:
			selected_party_idx = idx_copy
			_refresh_view()
		)
		_party_box.add_child(btn)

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
		btn.pressed.connect(func() -> void: _on_buy_and_apply(iid_copy))
		row.add_child(btn)


func _on_buy_and_apply(item_id: String) -> void:
	if GuildhallTuningShop.purchase_and_apply(item_id, selected_party_idx):
		tuning_applied.emit(item_id, selected_party_idx)
		_status_lbl.text = "Applied %s cleanly!" % str(GuildhallTuningShop.SHOP_CATALOG[item_id]["name"])
		_refresh_view()
	else:
		_status_lbl.text = "Could not apply %s to the selected party member." % str(GuildhallTuningShop.SHOP_CATALOG[item_id]["name"])
