class_name VendingMachineUI
extends CanvasLayer

## Handcrafted Carved Aged-Bronze & Dark-Basalt Clunky Vending Machine UI
## (res://ui/vending_machine_ui.gd).
## - Uses real reusable pixel-art 9-slice StyleBoxTexture PNG assets from res://assets/ui/paleo_tech/
##   (zero StyleBoxFlat rectangles; strict TEXTURE_FILTER_NEAREST, zero blurry DOF):
##     * frame_bronze_outer.png       — thick chamfered aged-bronze outer frame w/ scrollwork & amber diamonds
##     * header_bronze_bar.png        — solid carved-bronze top header bar
##     * recessed_slate_pill.png      — recessed dark-obsidian currency pill (₽) & feedback status strip
##     * plaque_slate_row.png / hover / plaque_amber_selected.png — inset-notched beveled drink row plaques
##     * btn_crimson_bronze.png / focus — compact centered beveled crimson-bronze LEAVE MACHINE [ESC] button
## - Exact integer 2x nearest-neighbor bottle sprites (11x11 -> 22x22) filling row height cleanly.
## - Tight center-left (+HP) column spacing beside drink names & golden ▸ pointer outside left bevel.

signal drink_dispensed(result: Dictionary)
signal closed

const COL_MINT_BONUS: Color = Color("#5CE187")
const COL_GOLD_TITLE: Color = Color("#FFF2B8")
const COL_GOLD_PRICE: Color = Color("#FFD866")
const COL_ERR_RED: Color = Color("#F07474")

static var _bottle_tex_cache: Dictionary = {}
static var _pointer_tex_cache: ImageTexture = null

@export var location_label: String = "Tideglass Cove"
@export var style_outer_frame: StyleBoxTexture = null
@export var style_header_bar: StyleBoxTexture = null
@export var style_recessed_pill: StyleBoxTexture = null
@export var style_row_normal: StyleBoxTexture = null
@export var style_row_hover: StyleBoxTexture = null
@export var style_row_selected: StyleBoxTexture = null
@export var style_btn_crimson: StyleBoxTexture = null
@export var style_btn_crimson_focus: StyleBoxTexture = null

var _panel: PanelContainer = null
var _wallet_lbl: Label = null
var _status_lbl: Label = null
var _drink_buttons: Array[Button] = []
var _row_arrows: Array[TextureRect] = []
var _row_names: Array[Label] = []
var _row_heals: Array[Label] = []
var _row_prices: Array[Label] = []
var _close_btn: Button = null
var _close_cb: Callable = Callable()
var _purchase_cb: Callable = Callable()
var _drinks_data: Array[Dictionary] = []
var _rattle_tween: Tween = null


func configure(
	p_location: String,
	p_drinks: Array[Dictionary],
	p_purchase_cb: Callable = Callable(),
	p_close_cb: Callable = Callable()
) -> void:
	location_label = p_location
	_drinks_data = p_drinks.duplicate(true)
	_purchase_cb = p_purchase_cb
	_close_cb = p_close_cb


func _ready() -> void:
	name = "LuckyVendingMachineModal"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	if _drinks_data.is_empty():
		if GagEncounterManager != null:
			_drinks_data = GagEncounterManager.get_vending_drinks()
		else:
			_drinks_data = [
				{ "id": "fresh_water", "name": "Fresh Water", "price": 200, "heal": 50 },
				{ "id": "soda_pop", "name": "Volcanic Soda Pop", "price": 300, "heal": 60 },
				{ "id": "amber_lemonade", "name": "Cycad Lemonade", "price": 350, "heal": 80 },
			]
	_ensure_styleboxes()
	_build_ui()
	_wire_focus()
	_play_open_tween()


func _ensure_styleboxes() -> void:
	if style_outer_frame == null:
		style_outer_frame = MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 13.0, 11.0, 13.0, 11.0)
	if style_header_bar == null:
		style_header_bar = MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 9.0, 3.0, 7.0, 3.0)
	if style_recessed_pill == null:
		style_recessed_pill = MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 3.0, 7.0, 3.0)
	if style_row_normal == null:
		style_row_normal = MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 3.0, 9.0, 3.0)
	if style_row_hover == null:
		style_row_hover = MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 8.0, 3.0, 9.0, 3.0)
	if style_row_selected == null:
		style_row_selected = MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 3.0, 9.0, 3.0)
	if style_btn_crimson == null:
		style_btn_crimson = MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 12.0, 4.0, 12.0, 4.0)
	if style_btn_crimson_focus == null:
		style_btn_crimson_focus = MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 12.0, 4.0, 12.0, 4.0)


func _clone_with_padding(base: StyleBoxTexture, pl: float, pt: float, pr: float, pb: float) -> StyleBoxTexture:
	var sb := base.duplicate() as StyleBoxTexture
	sb.content_margin_left = pl
	sb.content_margin_top = pt
	sb.content_margin_right = pr
	sb.content_margin_bottom = pb
	return sb


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_request_close()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_W or kc == KEY_S:
			var nav := _get_nav_controls()
			if not nav.is_empty():
				var cur := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
				var idx := nav.find(cur)
				if idx < 0:
					idx = 0
				var delta_i := -1 if kc == KEY_W else 1
				var nxt := posmod(idx + delta_i, nav.size())
				nav[nxt].grab_focus()
				get_viewport().set_input_as_handled()
		elif kc == KEY_E:
			# Focused Button already handles KEY_ENTER / ui_accept natively; only KEY_E needs manual activation!
			var cur := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
			if cur is Button:
				(cur as Button).emit_signal("pressed")
				get_viewport().set_input_as_handled()


func _get_nav_controls() -> Array[Control]:
	var nav: Array[Control] = []
	for b in _drink_buttons:
		if is_instance_valid(b):
			nav.append(b)
	if is_instance_valid(_close_btn):
		nav.append(_close_btn)
	return nav


func _wire_focus() -> void:
	var nav := _get_nav_controls()
	UIFocusHelper.ensure_focus_mode_all(nav)
	UIFocusHelper.wire_vertical_list(nav, true)
	UIFocusHelper.focus_first_valid(nav, 0)
	_update_row_focus_visuals(0)


func _play_open_tween() -> void:
	if not is_instance_valid(_panel) or DisplayServer.get_name() == "headless":
		return
	_panel.modulate.a = 0.0
	_panel.scale = Vector2(0.96, 0.96)
	_panel.pivot_offset = Vector2(156.0, 96.0)
	var tw := create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _request_close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	closed.emit()
	if _close_cb.is_valid():
		_close_cb.call()
	else:
		queue_free()


func apply_dispense_result(res: Dictionary) -> void:
	if is_instance_valid(_wallet_lbl) and GameState != null:
		_wallet_lbl.text = GameState.format_pokedollars(GameState.wallet)
	if is_instance_valid(_status_lbl):
		_status_lbl.text = str(res.get("message", ""))
		if bool(res.get("got_bonus", false)):
			_status_lbl.add_theme_color_override("font_color", COL_MINT_BONUS)
			_trigger_lucky_rattle()
		elif bool(res.get("ok", false)):
			_status_lbl.add_theme_color_override("font_color", COL_GOLD_TITLE)
		else:
			_status_lbl.add_theme_color_override("font_color", COL_ERR_RED)


func _trigger_lucky_rattle() -> void:
	if not is_instance_valid(_panel) or not is_inside_tree():
		return
	if is_instance_valid(_rattle_tween):
		_rattle_tween.kill()
	var orig_x := _panel.position.x
	_rattle_tween = _panel.create_tween()
	_rattle_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_rattle_tween.tween_property(_panel, "position:x", orig_x - 3.0, 0.04)
	_rattle_tween.tween_property(_panel, "position:x", orig_x + 3.0, 0.04)
	_rattle_tween.tween_property(_panel, "position:x", orig_x - 2.0, 0.04)
	_rattle_tween.tween_property(_panel, "position:x", orig_x, 0.04)


func _update_row_focus_visuals(active_idx: int) -> void:
	for i in range(_row_arrows.size()):
		var is_act := (i == active_idx)
		if is_instance_valid(_row_arrows[i]):
			_row_arrows[i].modulate.a = 1.0 if is_act else 0.0
		if i < _row_names.size() and is_instance_valid(_row_names[i]):
			_row_names[i].add_theme_color_override("font_color", Color("#FFF8DC") if is_act else Color("#ECE3D0"))
		if i < _row_heals.size() and is_instance_valid(_row_heals[i]):
			_row_heals[i].add_theme_color_override("font_color", Color("#DCFAE2") if is_act else Color("#B5C8B8"))
		if i < _row_prices.size() and is_instance_valid(_row_prices[i]):
			_row_prices[i].add_theme_color_override("font_color", Color("#FFF3AE") if is_act else COL_GOLD_PRICE)


func _build_ui() -> void:
	var root := Control.new()
	root.name = "VendingMachineRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	# Light crisp scrim keeping Tideglass Cove razor-sharp around the modal (zero blur/DOF!)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.025, 0.04, 0.48)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	# 1. Thick Carved Aged-Bronze & Dark-Basalt 9-Slice Outer Frame (frame_bronze_outer.png)
	_panel = PanelContainer.new()
	_panel.name = "VendingMachinePanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(314.0, 0.0)
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_panel.add_theme_stylebox_override("panel", _clone_with_padding(style_outer_frame, 12.0, 11.0, 12.0, 11.0))
	center.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_panel.add_child(vb)

	var pfont := MesozoicUIStyle.get_pixel_font()
	var tfont := MesozoicUIStyle.get_title_font()

	# 2. Solid Carved-Bronze Top Header Plate (header_bronze_bar.png) with recessed ₽ currency pill
	var hdr_plate := PanelContainer.new()
	hdr_plate.name = "VendingHeaderPlate"
	hdr_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_plate.custom_minimum_size = Vector2(0.0, 22.0)
	hdr_plate.add_theme_stylebox_override("panel", _clone_with_padding(style_header_bar, 9.0, 3.0, 7.0, 3.0))
	vb.add_child(hdr_plate)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	hdr_plate.add_child(hdr)

	var title := Label.new()
	title.name = "VendingTitleLabel"
	title.text = "CLUNKY VENDING MACHINE — %s" % location_label.to_upper()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title.add_theme_font_override("font", tfont)
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", COL_GOLD_TITLE)
	title.add_theme_color_override("font_shadow_color", Color(0.09, 0.04, 0.01, 0.96))
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 1)
	hdr.add_child(title)

	var wallet_badge := PanelContainer.new()
	wallet_badge.name = "VendingCurrencyBadge"
	wallet_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wallet_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wallet_badge.add_theme_stylebox_override("panel", _clone_with_padding(style_recessed_pill, 7.0, 2.0, 7.0, 2.0))
	hdr.add_child(wallet_badge)

	_wallet_lbl = Label.new()
	_wallet_lbl.name = "VendingWalletLabel"
	_wallet_lbl.text = GameState.format_pokedollars(GameState.wallet) if GameState != null else "₽0"
	_wallet_lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_wallet_lbl.add_theme_font_override("font", tfont)
	_wallet_lbl.add_theme_font_size_override("font_size", 7)
	_wallet_lbl.add_theme_color_override("font_color", COL_GOLD_PRICE)
	_wallet_lbl.add_theme_color_override("font_shadow_color", Color(0.04, 0.03, 0.02, 0.92))
	_wallet_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_wallet_lbl.add_theme_constant_override("shadow_offset_y", 1)
	wallet_badge.add_child(_wallet_lbl)

	# 3. Recessed Dark-Basalt Feedback Strip (recessed_slate_pill.png)
	var status_bar := PanelContainer.new()
	status_bar.name = "VendingFeedbackStrip"
	status_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	status_bar.add_theme_stylebox_override("panel", _clone_with_padding(style_recessed_pill, 8.0, 4.0, 8.0, 4.0))
	vb.add_child(status_bar)

	_status_lbl = Label.new()
	_status_lbl.name = "VendingStatusLabel"
	_status_lbl.text = "Ice-cold island sodas! (10% chance to rattle & drop a FREE bonus drink!)"
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_status_lbl.add_theme_font_override("font", pfont)
	_status_lbl.add_theme_font_size_override("font_size", 6)
	_status_lbl.add_theme_color_override("font_color", Color("#D8CEBE"))
	status_bar.add_child(_status_lbl)

	# 4. Inset-Notched Beveled Drink Rows with Integer 2x Bottle Icons & Tightened Columns
	var list_margin := MarginContainer.new()
	list_margin.name = "VendingListMargin"
	list_margin.add_theme_constant_override("margin_left", 11)
	list_margin.add_theme_constant_override("margin_right", 2)
	list_margin.add_theme_constant_override("margin_top", 1)
	list_margin.add_theme_constant_override("margin_bottom", 1)
	vb.add_child(list_margin)

	var list_vb := VBoxContainer.new()
	list_vb.name = "VendingDrinkList"
	list_vb.add_theme_constant_override("separation", 4)
	list_margin.add_child(list_vb)

	var sb_norm := _clone_with_padding(style_row_normal, 8.0, 2.0, 9.0, 2.0)
	var sb_hov := _clone_with_padding(style_row_hover, 8.0, 2.0, 9.0, 2.0)
	var sb_foc := _clone_with_padding(style_row_selected, 8.0, 2.0, 9.0, 2.0)
	var sb_prs := _clone_with_padding(style_row_selected, 8.0, 3.0, 9.0, 1.0)
	var arrow_tex := get_selection_pointer_icon()

	_drink_buttons.clear()
	_row_arrows.clear()
	_row_names.clear()
	_row_heals.clear()
	_row_prices.clear()

	for i in range(_drinks_data.size()):
		var d: Dictionary = _drinks_data[i]
		var idx := i
		var did := str(d.get("id", "fresh_water"))
		var dname := str(d.get("name", "Fresh Water"))
		var dprice := int(d.get("price", 200))
		var dheal := int(d.get("heal", 50))

		var btn := Button.new()
		btn.name = "VendingBtn_" + did
		btn.custom_minimum_size = Vector2(0.0, 30.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_contents = false
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.text = ""
		btn.add_theme_stylebox_override("normal", sb_norm)
		btn.add_theme_stylebox_override("hover", sb_hov)
		btn.add_theme_stylebox_override("focus", sb_foc)
		btn.add_theme_stylebox_override("pressed", sb_prs)

		# Golden ▸ selection pointer positioned cleanly just outside the left bevel of the selected row!
		var ptr := TextureRect.new()
		ptr.name = "DrinkPointer"
		ptr.texture = arrow_tex
		ptr.position = Vector2(-11.0, 10.0)
		ptr.size = Vector2(9.0, 9.0)
		ptr.custom_minimum_size = Vector2(9.0, 9.0)
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ptr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ptr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ptr.modulate.a = 0.0
		btn.add_child(ptr)
		_row_arrows.append(ptr)

		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 12.0
		row.offset_right = -12.0
		row.offset_top = 3.0
		row.offset_bottom = -3.0
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 7)
		btn.add_child(row)

		# Exact integer 2x nearest-neighbor bottle sprite (11x11 -> 22x22) filling row height cleanly
		var ico := TextureRect.new()
		ico.name = "DrinkBottleIcon"
		ico.texture = get_drink_bottle_icon(did)
		ico.custom_minimum_size = Vector2(22.0, 22.0)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ico)

		# Fixed-width name column so (+50 HP) sits tightly center-left right beside drink names!
		var name_lbl := Label.new()
		name_lbl.name = "DrinkNameLabel"
		name_lbl.text = dname
		name_lbl.custom_minimum_size = Vector2(90.0, 0.0)
		name_lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_override("font", pfont)
		name_lbl.add_theme_font_size_override("font_size", 7)
		name_lbl.add_theme_color_override("font_color", Color("#ECE3D0"))
		name_lbl.add_theme_color_override("font_shadow_color", Color(0.05, 0.04, 0.04, 0.90))
		name_lbl.add_theme_constant_override("shadow_offset_x", 1)
		name_lbl.add_theme_constant_override("shadow_offset_y", 1)
		row.add_child(name_lbl)
		_row_names.append(name_lbl)

		var heal_lbl := Label.new()
		heal_lbl.name = "DrinkHealLabel"
		heal_lbl.text = "(+%d HP)" % dheal
		heal_lbl.custom_minimum_size = Vector2(48.0, 0.0)
		heal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		heal_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		heal_lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		heal_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heal_lbl.add_theme_font_override("font", pfont)
		heal_lbl.add_theme_font_size_override("font_size", 6)
		heal_lbl.add_theme_color_override("font_color", Color("#B5C8B8"))
		heal_lbl.add_theme_color_override("font_shadow_color", Color(0.05, 0.04, 0.04, 0.85))
		heal_lbl.add_theme_constant_override("shadow_offset_x", 1)
		heal_lbl.add_theme_constant_override("shadow_offset_y", 1)
		row.add_child(heal_lbl)
		_row_heals.append(heal_lbl)

		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(spacer)

		var price_lbl := Label.new()
		price_lbl.name = "DrinkPriceLabel"
		price_lbl.text = GameState.format_pokedollars(dprice) if GameState != null else ("₽%d" % dprice)
		price_lbl.custom_minimum_size = Vector2(36.0, 0.0)
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		price_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		price_lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price_lbl.add_theme_font_override("font", tfont)
		price_lbl.add_theme_font_size_override("font_size", 7)
		price_lbl.add_theme_color_override("font_color", COL_GOLD_PRICE)
		price_lbl.add_theme_color_override("font_shadow_color", Color(0.06, 0.03, 0.01, 0.92))
		price_lbl.add_theme_constant_override("shadow_offset_x", 1)
		price_lbl.add_theme_constant_override("shadow_offset_y", 1)
		row.add_child(price_lbl)
		_row_prices.append(price_lbl)

		btn.focus_entered.connect(func() -> void:
			_update_row_focus_visuals(idx)
			if AudioManager != null:
				AudioManager.play_ui_sfx("cursor", -2.0)
		)
		btn.mouse_entered.connect(func() -> void:
			_update_row_focus_visuals(idx)
		)
		btn.pressed.connect(func() -> void:
			var res: Dictionary = {}
			if _purchase_cb.is_valid():
				res = _purchase_cb.call(did) as Dictionary
			elif GagEncounterManager != null:
				res = GagEncounterManager.purchase_vending_drink(did, -1)
			if not res.is_empty():
				apply_dispense_result(res)
				drink_dispensed.emit(res)
		)
		list_vb.add_child(btn)
		_drink_buttons.append(btn)

	# 5. Compact, Centered Beveled Crimson & Aged-Bronze Action Button (btn_crimson_bronze.png)
	var footer_center := CenterContainer.new()
	footer_center.name = "VendingFooterCenter"
	footer_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(footer_center)

	_close_btn = Button.new()
	_close_btn.name = "VendingCloseButton"
	_close_btn.text = "LEAVE MACHINE [ESC]"
	_close_btn.custom_minimum_size = Vector2(146.0, 22.0)
	_close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_close_btn.add_theme_font_override("font", tfont)
	_close_btn.add_theme_font_size_override("font_size", 6)
	_close_btn.add_theme_stylebox_override("normal", _clone_with_padding(style_btn_crimson, 12.0, 4.0, 12.0, 4.0))
	_close_btn.add_theme_stylebox_override("hover", _clone_with_padding(style_btn_crimson_focus, 12.0, 4.0, 12.0, 4.0))
	_close_btn.add_theme_stylebox_override("focus", _clone_with_padding(style_btn_crimson_focus, 12.0, 4.0, 12.0, 4.0))
	_close_btn.add_theme_stylebox_override("pressed", _clone_with_padding(style_btn_crimson_focus, 12.0, 5.0, 12.0, 3.0))
	_close_btn.add_theme_color_override("font_color", Color("#FAF0E6"))
	_close_btn.add_theme_color_override("font_hover_color", Color("#FFF8D8"))
	_close_btn.add_theme_color_override("font_focus_color", Color("#FFF8D8"))
	_close_btn.add_theme_color_override("font_pressed_color", Color("#FFE0A0"))
	_close_btn.focus_entered.connect(func() -> void:
		_update_row_focus_visuals(-1)
		if AudioManager != null:
			AudioManager.play_ui_sfx("cursor", -2.0)
	)
	_close_btn.pressed.connect(_request_close)
	footer_center.add_child(_close_btn)


static func get_selection_pointer_icon() -> ImageTexture:
	## Crisp 9x9 golden selection pointer (▸) with dark beveled outline & specular highlight.
	if _pointer_tex_cache != null:
		return _pointer_tex_cache
	var rows: PackedStringArray = PackedStringArray([
		"011000000",
		"013100000",
		"013310000",
		"013221000",
		"013222100",
		"012221000",
		"012210000",
		"012100000",
		"011000000",
	])
	var pal := {
		"1": Color("#1E1004"),
		"2": Color("#F4A236"),
		"3": Color("#FFF6BD"),
	}
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(9):
		for x in range(9):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	_pointer_tex_cache = ImageTexture.create_from_image(img)
	return _pointer_tex_cache


static func get_drink_bottle_icon(drink_id: String) -> ImageTexture:
	## Handcrafted 11x11 pixel-art bottle icons scaled by exact integer 2x (22x22) nearest-neighbor
	## so they fill drink row height cleanly with crisp pixel density:
	##  - fresh_water: Sleek crystal-blue water bottle with ice cap & white wave band
	##  - soda_pop: Classic flared-cap bulbous volcanic red glass soda bottle with ember label
	##  - amber_lemonade: Tapered green-capped sunny cycad lemonade bottle with leaf label
	var key := drink_id.strip_edges().to_lower()
	if _bottle_tex_cache.has(key):
		return _bottle_tex_cache[key] as ImageTexture

	var rows: PackedStringArray
	var pal: Dictionary
	if key.contains("soda"):
		# Classic chunky volcanic soda glass bottle with wide golden crown cap & ember crest
		rows = PackedStringArray([
			"00011111000",
			"0001CCC1000",
			"00001K10000",
			"0001HH21000",
			"001HH223100",
			"001HLLLL100",
			"001HLAAL100",
			"001HLLLL100",
			"001H2223100",
			"00122333100",
			"00011111000",
		])
		pal = {
			"1": Color("#240A0C"), # dark ink outline
			"C": Color("#FFD05A"), # bright gold fizz crown cap
			"K": Color("#9A5E18"), # neck collar
			"H": Color("#FF987E"), # glass specular highlight
			"2": Color("#E83B30"), # vibrant volcanic soda crimson
			"3": Color("#901B1A"), # shaded ruby glass
			"L": Color("#FFF2CA"), # crisp cream label
			"A": Color("#F49622"), # amber volcano emblem
		}
	elif key.contains("lemon"):
		# Tapered cycad lemonade bottle with lush green cap & sunny yellow-lime glow
		rows = PackedStringArray([
			"00001110000",
			"00001C10000",
			"00011K11000",
			"001HH223100",
			"001H2223100",
			"001HLLLL100",
			"001HLAAL100",
			"001HLLLL100",
			"001H2233100",
			"00012331000",
			"00001110000",
		])
		pal = {
			"1": Color("#1A2A0C"), # dark outline
			"C": Color("#5ED86E"), # fresh cycad green cap
			"K": Color("#387A3C"), # neck ring
			"H": Color("#FFFDA8"), # bright citrus glass specular
			"2": Color("#D6EC3A"), # sunny yellow-lime lemonade
			"3": Color("#7EA826"), # citrus-lime shadow
			"L": Color("#F8FAE0"), # crisp label
			"A": Color("#40B856"), # cycad leaf motif
		}
	else:
		# Sleek Fresh Water spring bottle with bright ice-blue cap & wave label
		rows = PackedStringArray([
			"00001110000",
			"00001C10000",
			"00011K11000",
			"001HH223100",
			"001H2223100",
			"001HLLLL100",
			"001HLAAL100",
			"001HLLLL100",
			"001H2223100",
			"00122233100",
			"00011111000",
		])
		pal = {
			"1": Color("#0E2036"), # dark ink outline
			"C": Color("#E6F8FF"), # crisp ice-white cap
			"K": Color("#58B0E6"), # cap collar
			"H": Color("#AEF4FF"), # crystal glass specular shine
			"2": Color("#38AEF2"), # clear spring water blue
			"3": Color("#1C62A8"), # deep cobalt shadow
			"L": Color("#F2FAFF"), # crisp white label
			"A": Color("#28DCF4"), # cyan wave emblem
		}

	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(11):
		for x in range(11):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	# Exact integer 2x nearest-neighbor scale (11x11 -> 22x22)
	img.resize(22, 22, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)
	_bottle_tex_cache[key] = tex
	return tex
