class_name ShopQuantityModal
extends CanvasLayer

## Classic Pokémon Poké-Mart style "HOW MANY?" Quantity Selector Modal (res://ui/shop_quantity_modal.gd).
## Reusable across ShopPopup (Med-Bay / Tech-Mart Clerk), TradingPostShopPopup, RimwatchTrainingShop,
## BattleTowerShop, and BerryStallNPC.
##  - Carved aged-bronze & dark-basalt 9-slice StyleBoxTexture framing (0 StyleBoxFlat, TEXTURE_FILTER_NEAREST)
##  - Mouse buttons: [-10] [-1] [ x01 ] [+1] [+10] [MAX] + [CONFIRM] / [CANCEL]
##  - Classic Pokémon Keyboard & Gamepad shortcuts:
##      [W / Up / D-Pad Up]: +1 (wraps max -> 1)
##      [S / Down / D-Pad Down]: -1 (wraps 1 -> max)
##      [D / Right / D-Pad Right]: +10
##      [A / Left / D-Pad Left]: -10
##      [E / Enter / Space / Gamepad A]: Confirm purchase/sale
##      [ESC / Gamepad B]: Cancel without closing the parent shop
##  - Live Total Cost, Remaining Wallet/BP preview, and classic Poké Ball x10+ Premier Ball bonus callout!

signal confirmed(quantity: int)
signal cancelled

const MAX_STACK_QTY: int = 99

var mode: String = "buy" # "buy", "bp", "sell"
var item_id: String = ""
var item_name: String = "ITEM"
var unit_price: int = 0
var owned_count: int = 0
var max_qty: int = 1
var current_qty: int = 1
var pixel_font: Font = null
var item_icon: Texture2D = null
var _on_confirm_cb: Callable = Callable()

var _qty_lbl: Label = null
var _total_lbl: Label = null
var _after_lbl: Label = null
var _bonus_lbl: Label = null
var _confirm_btn: Button = null
var _minus10_btn: Button = null
var _minus1_btn: Button = null
var _plus1_btn: Button = null
var _plus10_btn: Button = null
var _max_btn: Button = null
var _cancel_btn: Button = null


static func open_for(host: Node, cfg: Dictionary) -> ShopQuantityModal:
	var modal := ShopQuantityModal.new()
	modal.configure(cfg)
	if is_instance_valid(host):
		host.add_child(modal)
	return modal


func configure(cfg: Dictionary) -> void:
	mode = str(cfg.get("mode", "buy")).strip_edges().to_lower()
	item_id = str(cfg.get("item_id", "")).strip_edges().to_lower()
	item_name = str(cfg.get("item_name", item_id.replace("_", " ").capitalize())).strip_edges()
	unit_price = maxi(0, int(cfg.get("unit_price", 0)))
	owned_count = maxi(0, int(cfg.get("owned", int(GameState.bag.get(item_id, 0)) if GameState != null else 0)))
	pixel_font = cfg.get("pixel_font", null) as Font
	item_icon = cfg.get("icon", null) as Texture2D
	if cfg.get("on_confirm") is Callable:
		_on_confirm_cb = cfg["on_confirm"] as Callable

	var computed_max := int(cfg.get("max_qty", 0))
	if computed_max <= 0:
		if mode == "sell":
			computed_max = owned_count
		elif mode == "bp":
			var bp_avail := GameState.battle_points if GameState != null else 0
			computed_max = int(bp_avail / unit_price) if unit_price > 0 else 1
		else:
			var wallet_avail := GameState.wallet if GameState != null else 0
			computed_max = int(wallet_avail / unit_price) if unit_price > 0 else MAX_STACK_QTY
	max_qty = clampi(computed_max, 1, MAX_STACK_QTY)
	current_qty = clampi(int(cfg.get("initial_qty", 1)), 1, max_qty)


func _ready() -> void:
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	if item_icon == null:
		item_icon = _resolve_default_icon()
	_build_ui()
	_refresh_readout()
	if is_instance_valid(_confirm_btn):
		_confirm_btn.call_deferred("grab_focus")


func _resolve_default_icon() -> Texture2D:
	if not item_id.is_empty():
		if PokeBallDatabase.is_ball_item(item_id):
			return PokeBallDatabase.get_ball_texture(item_id, false, false)
		if RelicManager.has_relic_def(item_id):
			var rtex := RelicManager.get_relic_icon_texture(item_id)
			if rtex != null:
				return rtex
	var hint := "BP" if mode == "bp" else ("TREASURE" if mode == "sell" else "RECOVERY")
	return HD2DMenuIcons.get_item_preview_icon(item_id, hint, MesozoicUIStyle.COL_AMBER_GOLD)


func get_quantity() -> int:
	return current_qty


func set_quantity(qty: int, play_sfx: bool = true) -> void:
	var clamped := clampi(qty, 1, max_qty)
	if clamped == current_qty:
		return
	current_qty = clamped
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	_refresh_readout()


func step_quantity(delta: int, wrap_single: bool = false) -> void:
	if max_qty <= 1:
		return
	var next_q := current_qty + delta
	if wrap_single and absi(delta) == 1:
		if next_q > max_qty:
			next_q = 1
		elif next_q < 1:
			next_q = max_qty
	else:
		next_q = clampi(next_q, 1, max_qty)
	set_quantity(next_q, true)


func confirm() -> void:
	var chosen := current_qty
	var cb := _on_confirm_cb
	_on_confirm_cb = Callable()
	confirmed.emit(chosen)
	if cb.is_valid():
		cb.call(chosen)
	queue_free()


func cancel() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	cancelled.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_W, KEY_UP:
					get_viewport().set_input_as_handled()
					step_quantity(1, true)
					return
				KEY_S, KEY_DOWN:
					get_viewport().set_input_as_handled()
					step_quantity(-1, true)
					return
				KEY_D, KEY_RIGHT:
					get_viewport().set_input_as_handled()
					step_quantity(10, false)
					return
				KEY_A, KEY_LEFT:
					get_viewport().set_input_as_handled()
					step_quantity(-10, false)
					return
				KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					get_viewport().set_input_as_handled()
					confirm()
					return
				KEY_ESCAPE:
					get_viewport().set_input_as_handled()
					cancel()
					return
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_DPAD_UP:
					get_viewport().set_input_as_handled()
					step_quantity(1, true)
					return
				JOY_BUTTON_DPAD_DOWN:
					get_viewport().set_input_as_handled()
					step_quantity(-1, true)
					return
				JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
					get_viewport().set_input_as_handled()
					step_quantity(10, false)
					return
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
					get_viewport().set_input_as_handled()
					step_quantity(-10, false)
					return
				JOY_BUTTON_A:
					get_viewport().set_input_as_handled()
					confirm()
					return
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					cancel()
					return


func _build_ui() -> void:
	var root := Control.new()
	root.name = "ShopQuantityModalRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	MesozoicUIStyle.apply_theme(root)
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.58)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var frame := PanelContainer.new()
	frame.name = "ShopQuantityFrame"
	frame.custom_minimum_size = Vector2(264.0, 0.0)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 7.0, 9.0, 7.0))
	center.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	frame.add_child(vb)

	# 1. Header Banner
	var hdr := PanelContainer.new()
	hdr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 10.0, 2.5, 10.0, 2.5))
	vb.add_child(hdr)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 4)
	hdr.add_child(hdr_hb)

	var hdr_title := Label.new()
	hdr_title.name = "QtyHeaderTitle"
	hdr_title.text = "SELL ITEM · HOW MANY?" if mode == "sell" else ("EXCHANGE BP · HOW MANY?" if mode == "bp" else "BUY ITEM · HOW MANY?")
	hdr_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(hdr_title, 6, MesozoicUIStyle.COL_AMBER_BRIGHT)
	hdr_hb.add_child(hdr_title)

	var max_badge := Label.new()
	max_badge.text = "MAX %d" % max_qty
	_style_lbl(max_badge, 5, Color("#E4D2AA"))
	hdr_hb.add_child(max_badge)

	# 2. Item Summary Plaque
	var item_card := PanelContainer.new()
	item_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	item_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 4.0, 8.0, 4.0))
	vb.add_child(item_card)

	var item_hb := HBoxContainer.new()
	item_hb.add_theme_constant_override("separation", 6)
	item_card.add_child(item_hb)

	if item_icon != null:
		var ic := TextureRect.new()
		ic.texture = item_icon
		ic.custom_minimum_size = Vector2(16.0, 16.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		item_hb.add_child(ic)

	var item_info := VBoxContainer.new()
	item_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_info.add_theme_constant_override("separation", 1)
	item_hb.add_child(item_info)

	var nm_lbl := Label.new()
	nm_lbl.name = "QtyItemNameLabel"
	nm_lbl.text = item_name.to_upper()
	nm_lbl.clip_text = true
	nm_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_lbl(nm_lbl, 7, Color("#F8F1E1"))
	item_info.add_child(nm_lbl)

	var unit_str := ("%d BP each" % unit_price) if mode == "bp" else ("%s each" % GameState.format_pokedollars(unit_price))
	var meta_lbl := Label.new()
	meta_lbl.text = "IN BAG: %d   ·   %s" % [owned_count, unit_str]
	_style_lbl(meta_lbl, 5, Color("#C6B89A"))
	item_info.add_child(meta_lbl)

	# 3. Classic Pokémon Quantity Stepper Row: [-10] [-1] [ x 01 ] [+1] [+10] [MAX]
	var step_row := HBoxContainer.new()
	step_row.name = "QtyStepperRow"
	step_row.alignment = BoxContainer.ALIGNMENT_CENTER
	step_row.add_theme_constant_override("separation", 3)
	vb.add_child(step_row)

	_minus10_btn = _make_step_btn("-10", "QtyBtnMinus10", 26.0, func() -> void: step_quantity(-10, false))
	_minus1_btn = _make_step_btn("-1", "QtyBtnMinus1", 22.0, func() -> void: step_quantity(-1, true))
	step_row.add_child(_minus10_btn)
	step_row.add_child(_minus1_btn)

	var readout_plaque := PanelContainer.new()
	readout_plaque.name = "QtyReadoutPlaque"
	readout_plaque.custom_minimum_size = Vector2(56.0, 20.0)
	readout_plaque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	readout_plaque.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
	step_row.add_child(readout_plaque)

	_qty_lbl = Label.new()
	_qty_lbl.name = "QtyValueLabel"
	_qty_lbl.text = "x 01"
	_qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_lbl(_qty_lbl, 8, Color("#FFF4B8"))
	readout_plaque.add_child(_qty_lbl)

	_plus1_btn = _make_step_btn("+1", "QtyBtnPlus1", 22.0, func() -> void: step_quantity(1, true))
	_plus10_btn = _make_step_btn("+10", "QtyBtnPlus10", 26.0, func() -> void: step_quantity(10, false))
	_max_btn = _make_step_btn("MAX", "QtyBtnMax", 30.0, func() -> void: set_quantity(max_qty, true))
	step_row.add_child(_plus1_btn)
	step_row.add_child(_plus10_btn)
	step_row.add_child(_max_btn)

	# 4. Live Total Cost & Remaining Funds Plaque
	var cost_card := PanelContainer.new()
	cost_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cost_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(cost_card)

	var cost_vb := VBoxContainer.new()
	cost_vb.add_theme_constant_override("separation", 2)
	cost_card.add_child(cost_vb)

	var cost_hb := HBoxContainer.new()
	cost_hb.add_theme_constant_override("separation", 6)
	cost_vb.add_child(cost_hb)

	_total_lbl = Label.new()
	_total_lbl.name = "QtyTotalCostLabel"
	_total_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(_total_lbl, 6, Color("#FFD96A"))
	cost_hb.add_child(_total_lbl)

	_after_lbl = Label.new()
	_after_lbl.name = "QtyAfterWalletLabel"
	_after_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_lbl(_after_lbl, 5, Color("#98E2B4"))
	cost_hb.add_child(_after_lbl)

	_bonus_lbl = Label.new()
	_bonus_lbl.name = "QtyBonusLabel"
	_bonus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bonus_lbl.visible = false
	_style_lbl(_bonus_lbl, 5, Color("#FFE26A"))
	cost_vb.add_child(_bonus_lbl)

	# 5. Confirm / Cancel Row
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 5)
	vb.add_child(btn_row)

	_confirm_btn = Button.new()
	_confirm_btn.name = "QtyConfirmBtn"
	_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_btn.custom_minimum_size = Vector2(118.0, 18.0)
	_confirm_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(_confirm_btn, pixel_font, 6, true, false)
	_confirm_btn.pressed.connect(confirm)
	btn_row.add_child(_confirm_btn)

	_cancel_btn = Button.new()
	_cancel_btn.name = "QtyCancelBtn"
	_cancel_btn.text = "CANCEL [ESC]"
	_cancel_btn.custom_minimum_size = Vector2(76.0, 18.0)
	_cancel_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(_cancel_btn, pixel_font, 5, false, true)
	_cancel_btn.pressed.connect(cancel)
	btn_row.add_child(_cancel_btn)

	# 6. Classic Pokémon Control Hint Footer
	var hint_lbl := Label.new()
	hint_lbl.text = "[W/S] ±1  ·  [A/D] ±10  ·  [E/ENTER] Confirm  ·  [ESC] Cancel"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(hint_lbl, 4, Color("#BEB29A"))
	vb.add_child(hint_lbl)


func _make_step_btn(txt: String, node_name: String, min_w: float, cb: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = txt
	b.custom_minimum_size = Vector2(min_w, 18.0)
	b.focus_mode = Control.FOCUS_NONE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(b, pixel_font, 5, false, false)
	b.pressed.connect(cb)
	return b


func _refresh_readout() -> void:
	if is_instance_valid(_qty_lbl):
		_qty_lbl.text = "x %02d" % current_qty
	var total := unit_price * current_qty
	if mode == "sell":
		var after_w := (GameState.wallet if GameState != null else 0) + total
		if is_instance_valid(_total_lbl):
			_total_lbl.text = "EARN: +%s" % GameState.format_pokedollars(total)
		if is_instance_valid(_after_lbl):
			_after_lbl.text = "AFTER: %s" % GameState.format_pokedollars(after_w)
		if is_instance_valid(_confirm_btn):
			_confirm_btn.text = "SELL x%d (+%s)" % [current_qty, GameState.format_pokedollars(total)]
	elif mode == "bp":
		var after_bp := maxi(0, (GameState.battle_points if GameState != null else 0) - total)
		if is_instance_valid(_total_lbl):
			_total_lbl.text = "TOTAL: %d BP" % total
		if is_instance_valid(_after_lbl):
			_after_lbl.text = "LEFT: %d BP" % after_bp
		if is_instance_valid(_confirm_btn):
			_confirm_btn.text = "EXCHANGE x%d (%d BP)" % [current_qty, total]
	else:
		var after_w := maxi(0, (GameState.wallet if GameState != null else 0) - total)
		if is_instance_valid(_total_lbl):
			_total_lbl.text = "TOTAL: %s" % GameState.format_pokedollars(total)
		if is_instance_valid(_after_lbl):
			_after_lbl.text = "LEFT: %s" % GameState.format_pokedollars(after_w)
		if is_instance_valid(_confirm_btn):
			_confirm_btn.text = "BUY x%d (%s)" % [current_qty, GameState.format_pokedollars(total)]

	var is_poke_ball := (mode == "buy") and PokeBallDatabase.is_ball_item(item_id) and PokeBallDatabase.normalize_ball_id(item_id) == "poke_ball"
	if is_instance_valid(_bonus_lbl):
		if is_poke_ball:
			_bonus_lbl.visible = true
			if current_qty >= 10:
				var bonus_p: int = int(current_qty / 10)
				_bonus_lbl.text = "★ BONUS: +%d FREE PREMIER BALL%s!" % [bonus_p, "S" if bonus_p > 1 else ""]
				_bonus_lbl.add_theme_color_override("font_color", Color("#FFE26A"))
			else:
				_bonus_lbl.text = "Tip: Buy 10+ Poké Balls for a free Premier Ball!"
				_bonus_lbl.add_theme_color_override("font_color", Color("#C4AA74"))
		else:
			_bonus_lbl.visible = false

	if is_instance_valid(_minus10_btn):
		_minus10_btn.disabled = current_qty <= 1
	if is_instance_valid(_minus1_btn):
		_minus1_btn.disabled = max_qty <= 1
	if is_instance_valid(_plus1_btn):
		_plus1_btn.disabled = max_qty <= 1
	if is_instance_valid(_plus10_btn):
		_plus10_btn.disabled = current_qty >= max_qty
	if is_instance_valid(_max_btn):
		_max_btn.disabled = current_qty >= max_qty


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
