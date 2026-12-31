class_name RelicPlateAppraiserModal
extends CanvasLayer

## Webb's Carved-Bronze Relic & Arceus Plate Appraiser Modal
## (res://ui/relic_plate_appraiser_modal.gd).
## - Tab 1: All 17 Arceus Multitype Plates (flame_plate -> pixie_plate) with Type badge
##   and live 3-color Judgment palette preview from MultitypeHelper.
## - Tab 2: Curated Held Relics appraisal & trade catalog.

signal closed
signal item_acquired(item_id: String, qty: int)

const CURATED_HELD_RELICS: Array[Dictionary] = [
	{ "id": "life_orb",        "name": "Life Orb",        "price": 6500, "desc": "+30% attack power; 8% recoil per hit." },
	{ "id": "leftovers",       "name": "Leftovers",       "price": 5500, "desc": "Restores 4% max HP every 4.0s in combat." },
	{ "id": "focus_sash",      "name": "Focus Sash",      "price": 4500, "desc": "Endures a lethal hit from full HP with 1 HP." },
	{ "id": "weakness_policy", "name": "Weakness Policy", "price": 5000, "desc": "Doubles outgoing damage after surviving a SE hit." },
	{ "id": "assault_vest",    "name": "Assault Vest",    "price": 6000, "desc": "1.45x Sp. Def; locks status moves." },
	{ "id": "apex_scarf",      "name": "Apex Scarf",      "price": 7500, "desc": "-25% move cooldown (0.85s floor) & +20% speed." },
	{ "id": "geyser_feather",  "name": "Geyser Feather",  "price": 5500, "desc": "-12% move cooldown & +12% arena speed." },
	{ "id": "clear_amulet",    "name": "Clear Amulet",    "price": 4200, "desc": "Prevents opponent moves from lowering stats." },
	{ "id": "eviolite",        "name": "Eviolite",        "price": 5000, "desc": "1.5x Def & Sp. Def if holder can still evolve." },
	{ "id": "booster_energy",  "name": "Booster Energy",  "price": 6000, "desc": "Triggers Protosynthesis for Ancient Paradox species." },
]

const PLATE_PRICE: int = 9000

var active_tab: int = 0 # 0 = Arceus Plates, 1 = Held Relics
var selected_plate_id: String = "flame_plate"

var _wallet_lbl: Label = null
var _tab_plates_btn: Button = null
var _tab_relics_btn: Button = null
var _close_btn: Button = null
var _sel_btns: Array[Button] = []
var _buy_btns: Array[Button] = []
var _list_box: VBoxContainer = null
var _preview_title_lbl: Label = null
var _preview_type_lbl: Label = null
var _preview_desc_lbl: Label = null
var _swatch_rects: Array[ColorRect] = []
var _status_lbl: Label = null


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
		return
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		var jb := (event as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_LEFT_SHOULDER or jb == JOY_BUTTON_RIGHT_SHOULDER:
			active_tab = 1 - active_tab
			if AudioManager != null:
				AudioManager.play_sfx("ui_tab_switch", 0.0, -3.0)
			_refresh_view()
			get_viewport().set_input_as_handled()


func close_modal() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var tfnt := MesozoicUIStyle.get_title_font()

	var root := Control.new()
	root.name = "RelicPlateAppraiserModalRoot"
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
	panel.custom_minimum_size = Vector2(354, 214)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	cc.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	# Header
	var hdr := PanelContainer.new()
	hdr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(hdr)

	var hhb := HBoxContainer.new()
	hhb.add_theme_constant_override("separation", 6)
	hdr.add_child(hhb)

	var title := Label.new()
	title.text = "WEBB · RELIC & PLATE APPRAISER"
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

	# Tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	vb.add_child(tab_row)

	_tab_plates_btn = Button.new()
	_tab_plates_btn.text = "ARCEUS PLATES (17)"
	_tab_plates_btn.pressed.connect(func() -> void:
		active_tab = 0
		_refresh_view()
	)
	tab_row.add_child(_tab_plates_btn)

	_tab_relics_btn = Button.new()
	_tab_relics_btn.text = "HELD RELICS"
	_tab_relics_btn.pressed.connect(func() -> void:
		active_tab = 1
		_refresh_view()
	)
	tab_row.add_child(_tab_relics_btn)

	# Split body: scrollable list + Judgment color preview pane
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	vb.add_child(body)

	var list_tray := PanelContainer.new()
	list_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	list_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(list_tray)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	list_tray.add_child(scroll)

	var l_pad := MarginContainer.new()
	l_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_pad.add_theme_constant_override("margin_right", 8)
	scroll.add_child(l_pad)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	l_pad.add_child(_list_box)

	var preview_tray := PanelContainer.new()
	preview_tray.custom_minimum_size = Vector2(108, 0)
	preview_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 5.0, 6.0, 5.0))
	body.add_child(preview_tray)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 4)
	preview_tray.add_child(pvb)

	_preview_title_lbl = Label.new()
	_preview_title_lbl.add_theme_font_override("font", tfnt)
	_preview_title_lbl.add_theme_font_size_override("font_size", 6)
	_preview_title_lbl.add_theme_color_override("font_color", Color("#FFE28A"))
	pvb.add_child(_preview_title_lbl)

	_preview_type_lbl = Label.new()
	_preview_type_lbl.add_theme_font_override("font", fnt)
	_preview_type_lbl.add_theme_font_size_override("font_size", 5)
	pvb.add_child(_preview_type_lbl)

	var sw_lbl := Label.new()
	sw_lbl.text = "JUDGMENT PALETTE:"
	sw_lbl.add_theme_font_override("font", fnt)
	sw_lbl.add_theme_font_size_override("font_size", 5)
	sw_lbl.add_theme_color_override("font_color", Color("#C8BEA8"))
	pvb.add_child(sw_lbl)

	var sw_row := HBoxContainer.new()
	sw_row.add_theme_constant_override("separation", 4)
	pvb.add_child(sw_row)
	_swatch_rects.clear()
	for i in range(3):
		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(28, 16)
		sw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sw_row.add_child(sw)
		_swatch_rects.append(sw)

	_preview_desc_lbl = Label.new()
	_preview_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_desc_lbl.add_theme_font_override("font", fnt)
	_preview_desc_lbl.add_theme_font_size_override("font_size", 5)
	_preview_desc_lbl.add_theme_color_override("font_color", Color("#E6DCC2"))
	pvb.add_child(_preview_desc_lbl)

	_status_lbl = Label.new()
	_status_lbl.text = "Inspect any Arceus Plate to preview its Multitype Judgment color spectrum."
	_status_lbl.add_theme_font_override("font", fnt)
	_status_lbl.add_theme_font_size_override("font_size", 5)
	_status_lbl.add_theme_color_override("font_color", Color("#D8CEB6"))
	vb.add_child(_status_lbl)


func _refresh_view() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var money: int = GameState.currency if GameState != null else 0
	var shards: int = GameState.get_relic_shards() if (GameState != null and GameState.has_method("get_relic_shards")) else 0
	_wallet_lbl.text = "₽%d | %d SHARDS" % [money, shards]
	MesozoicUIStyle.style_bronze_button(_tab_plates_btn, fnt, 5, active_tab == 0)
	MesozoicUIStyle.style_bronze_button(_tab_relics_btn, fnt, 5, active_tab == 1)

	for ch in _list_box.get_children():
		ch.queue_free()
	_sel_btns.clear()
	_buy_btns.clear()

	var focus_sel_idx: int = 0
	if active_tab == 0:
		var p_idx: int = 0
		for raw_pid in MultitypeHelper.PLATE_TABLE.keys():
			var pid := str(raw_pid)
			var disp_type := MultitypeHelper.resolve_arceus_display_type(pid)
			var pal := MultitypeHelper.resolve_judgment_palette(pid)
			var owned: int = int(GameState.bag.get(pid, 0)) if GameState != null else 0

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 3)
			_list_box.add_child(row)

			var dot := ColorRect.new()
			dot.custom_minimum_size = Vector2(10, 12)
			dot.color = pal[0]
			dot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row.add_child(dot)

			var sel_btn := Button.new()
			sel_btn.text = "%s [%s] x%d" % [pid.replace("_", " ").capitalize(), disp_type.to_upper(), owned]
			sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sel_btn.clip_text = true
			sel_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			MesozoicUIStyle.style_bronze_button(sel_btn, fnt, 5, pid == selected_plate_id)
			var pid_copy := pid
			sel_btn.pressed.connect(func() -> void:
				selected_plate_id = pid_copy
				_update_plate_preview(pid_copy)
			)
			sel_btn.focus_entered.connect(func() -> void:
				selected_plate_id = pid_copy
				_update_plate_preview(pid_copy)
			)
			row.add_child(sel_btn)
			_sel_btns.append(sel_btn)
			if pid == selected_plate_id:
				focus_sel_idx = p_idx

			var buy_btn := Button.new()
			buy_btn.text = "₽%d" % PLATE_PRICE
			var can_afford_p := money >= PLATE_PRICE
			buy_btn.disabled = not can_afford_p
			MesozoicUIStyle.style_bronze_button(buy_btn, fnt, 5, can_afford_p)
			buy_btn.pressed.connect(func() -> void: _buy_item(pid_copy, PLATE_PRICE))
			row.add_child(buy_btn)
			_buy_btns.append(buy_btn)
			p_idx += 1
		_update_plate_preview(selected_plate_id)
	else:
		for entry in CURATED_HELD_RELICS:
			var rid := str(entry["id"])
			var rname := str(entry["name"])
			var price := int(entry["price"])
			var owned: int = int(GameState.bag.get(rid, 0)) if GameState != null else 0

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 3)
			_list_box.add_child(row)

			var sel_btn := Button.new()
			sel_btn.text = "%s (x%d)" % [rname, owned]
			sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sel_btn.clip_text = true
			sel_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			MesozoicUIStyle.style_bronze_button(sel_btn, fnt, 5, false)
			var entry_copy := entry
			sel_btn.pressed.connect(func() -> void: _update_relic_preview(entry_copy))
			sel_btn.focus_entered.connect(func() -> void: _update_relic_preview(entry_copy))
			row.add_child(sel_btn)
			_sel_btns.append(sel_btn)

			var buy_btn := Button.new()
			buy_btn.text = "₽%d" % price
			var can_afford_r := money >= price
			buy_btn.disabled = not can_afford_r
			MesozoicUIStyle.style_bronze_button(buy_btn, fnt, 5, can_afford_r)
			var rid_copy := rid
			buy_btn.pressed.connect(func() -> void: _buy_item(rid_copy, price))
			row.add_child(buy_btn)
			_buy_btns.append(buy_btn)
		_update_relic_preview(CURATED_HELD_RELICS[0])

	var top_tabs: Array = []
	if is_instance_valid(_tab_plates_btn):
		top_tabs.append(_tab_plates_btn)
	if is_instance_valid(_tab_relics_btn):
		top_tabs.append(_tab_relics_btn)
	if is_instance_valid(_close_btn):
		top_tabs.append(_close_btn)
	UIFocusHelper.ensure_focus_mode_all(top_tabs)
	UIFocusHelper.wire_horizontal_row(top_tabs, true)
	UIFocusHelper.ensure_focus_mode_all(_sel_btns)
	UIFocusHelper.ensure_focus_mode_all(_buy_btns)
	UIFocusHelper.wire_vertical_list(_sel_btns, false)
	UIFocusHelper.wire_vertical_list(_buy_btns, false)
	for i in range(mini(_sel_btns.size(), _buy_btns.size())):
		_sel_btns[i].focus_neighbor_right = _buy_btns[i].get_path()
		_buy_btns[i].focus_neighbor_left = _sel_btns[i].get_path()
	var active_tab_btn: Control = _tab_plates_btn if active_tab == 0 else _tab_relics_btn
	if not _sel_btns.is_empty():
		for tb in top_tabs:
			if tb is Control:
				(tb as Control).focus_neighbor_bottom = _sel_btns[0].get_path()
		if is_instance_valid(active_tab_btn):
			_sel_btns[0].focus_neighbor_top = active_tab_btn.get_path()
			if not _buy_btns.is_empty():
				_buy_btns[0].focus_neighbor_top = active_tab_btn.get_path()
		_sel_btns[clampi(focus_sel_idx, 0, _sel_btns.size() - 1)].call_deferred("grab_focus")
	elif is_instance_valid(active_tab_btn):
		active_tab_btn.call_deferred("grab_focus")


func _update_plate_preview(plate_id: String) -> void:
	var disp_type := MultitypeHelper.resolve_arceus_display_type(plate_id)
	var pal := MultitypeHelper.resolve_judgment_palette(plate_id)
	_preview_title_lbl.text = plate_id.replace("_", " ").to_upper()
	_preview_type_lbl.text = "TYPE: %s (+20%%)" % disp_type.to_upper()
	_preview_type_lbl.add_theme_color_override("font_color", pal[1] if pal.size() > 1 else Color("#FFE28A"))
	for i in range(mini(3, _swatch_rects.size())):
		_swatch_rects[i].color = pal[i] if i < pal.size() else Color.WHITE
	_preview_desc_lbl.text = "Attunes Arceus & Judgment to %s with custom 3-tone celestial beam colors." % disp_type


func _update_relic_preview(entry: Dictionary) -> void:
	_preview_title_lbl.text = str(entry.get("name", "RELIC")).to_upper()
	_preview_type_lbl.text = "HELD RELIC · ₽%d" % int(entry.get("price", 0))
	_preview_type_lbl.add_theme_color_override("font_color", Color("#FFBE3B"))
	var def_pal := MultitypeHelper.resolve_judgment_palette("")
	for i in range(mini(3, _swatch_rects.size())):
		_swatch_rects[i].color = def_pal[i]
	_preview_desc_lbl.text = str(entry.get("desc", ""))


func _buy_item(item_id: String, price: int) -> void:
	if GameState == null:
		return
	if GameState.currency < price:
		_status_lbl.text = "Not enough ₽! You need ₽%d for %s." % [price, item_id.replace("_", " ").capitalize()]
		return
	GameState.currency -= price
	GameState.add_item(item_id, 1, true)
	item_acquired.emit(item_id, 1)
	_status_lbl.text = "Appraised & acquired %s!" % item_id.replace("_", " ").capitalize()
	if AudioManager != null:
		AudioManager.play_sfx("item_pickup")
	_refresh_view()
