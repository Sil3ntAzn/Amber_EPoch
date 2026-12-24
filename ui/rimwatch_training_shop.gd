class_name RimwatchTrainingShop
extends CanvasLayer

## Rimwatch Camp Super Training & Nature Mints Specialist Shop (res://ui/rimwatch_training_shop.gd).
## Late-game Battle Tower competitive preparation economy sink in Rimwatch Camp:
##  - Tab 0: NATURE MINTS (Adjusts stat-modifier nature without altering personality)
##  - Tab 1: AMBER BOTTLE CAPS (Hyper-Trains 1 IV or all 6 IVs to 31 potential)
##  - Tab 2: ABILITY CAPSULES (Switches standard ability or unlocks Hidden Ability via Patch)

signal closed
signal item_purchased(item_id: String, qty: int, cost: int)
signal training_applied(kind: String, party_index: int, detail: Dictionary)

enum ShopTab { MINTS = 0, BOTTLE_CAPS = 1, ABILITY_GEAR = 2 }

const TAB_LABELS: Array[String] = ["NATURE MINTS", "AMBER BOTTLE CAPS", "ABILITY CAPSULES"]

const CATALOG: Dictionary = {
	ShopTab.MINTS: [
		{ "id": "adamant_mint", "name": "Adamant Mint", "price": 10000, "desc": "+ATK / -SP.ATK stat nature (personality preserved)." },
		{ "id": "modest_mint",  "name": "Modest Mint",  "price": 10000, "desc": "+SP.ATK / -ATK stat nature (personality preserved)." },
		{ "id": "jolly_mint",   "name": "Jolly Mint",   "price": 10000, "desc": "+SPD / -SP.ATK stat nature (personality preserved)." },
		{ "id": "timid_mint",   "name": "Timid Mint",   "price": 10000, "desc": "+SPD / -ATK stat nature (personality preserved)." },
		{ "id": "bold_mint",    "name": "Bold Mint",    "price": 10000, "desc": "+DEF / -ATK stat nature (personality preserved)." },
		{ "id": "impish_mint",  "name": "Impish Mint",  "price": 10000, "desc": "+DEF / -SP.ATK stat nature (personality preserved)." },
		{ "id": "calm_mint",    "name": "Calm Mint",    "price": 10000, "desc": "+SP.DEF / -ATK stat nature (personality preserved)." },
		{ "id": "careful_mint", "name": "Careful Mint", "price": 10000, "desc": "+SP.DEF / -SP.ATK stat nature (personality preserved)." },
	],
	ShopTab.BOTTLE_CAPS: [
		{ "id": "amber_bottle_cap",      "name": "Amber Bottle Cap",      "price": 15000, "desc": "Hyper-Trains 1 chosen stat IV to 31 for Battle Tower readiness." },
		{ "id": "gold_amber_bottle_cap", "name": "Gold Amber Bottle Cap", "price": 50000, "desc": "Hyper-Trains ALL 6 stat IVs to 31 potential in one session!" },
	],
	ShopTab.ABILITY_GEAR: [
		{ "id": "ability_capsule", "name": "Ability Capsule", "price": 20000, "desc": "Switches a creature between its standard species abilities." },
		{ "id": "ability_patch",   "name": "Ability Patch",   "price": 45000, "desc": "Unlocks a creature's rare Hidden Ability permanently." },
	],
}

var active_tab: int = ShopTab.MINTS
var _tab_btns: Array[Button] = []
var _buy_btns: Array[Button] = []
var _close_btn: Button = null
var _list_box: VBoxContainer = null
var _wallet_lbl: Label = null
var _status_lbl: Label = null
var _qty_modal: ShopQuantityModal = null


func _ready() -> void:
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 91
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	select_tab(ShopTab.MINTS, false)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_qty_modal):
		return
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		close_shop()
		return
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		var jb := (event as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_LEFT_SHOULDER:
			select_tab((active_tab - 1 + TAB_LABELS.size()) % TAB_LABELS.size(), true)
			get_viewport().set_input_as_handled()
		elif jb == JOY_BUTTON_RIGHT_SHOULDER:
			select_tab((active_tab + 1) % TAB_LABELS.size(), true)
			get_viewport().set_input_as_handled()


func close_shop() -> void:
	if is_instance_valid(_qty_modal):
		_qty_modal.queue_free()
		_qty_modal = null
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
	closed.emit()
	queue_free()


static func get_item_price(item_id: String) -> int:
	var key := item_id.strip_edges().to_lower()
	for tab_k in CATALOG.keys():
		for entry in (CATALOG[tab_k] as Array):
			if str((entry as Dictionary).get("id", "")) == key:
				return int((entry as Dictionary).get("price", 10000))
	return 0


func buy_item(item_id: String, qty: int = 1, auto_save: bool = false) -> Dictionary:
	var key := item_id.strip_edges().to_lower()
	var count := maxi(1, qty)
	var unit_price := get_item_price(key)
	if unit_price <= 0 or GameState == null:
		return { "ok": false, "reason": "unknown_item" }
	var total_cost := unit_price * count
	if GameState.wallet < total_cost:
		_set_status("Not enough Pokédollars! Need %s (have %s)." % [GameState.format_pokedollars(total_cost), GameState.format_pokedollars(GameState.wallet)], Color(1.0, 0.44, 0.36))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
		return { "ok": false, "reason": "insufficient_gold", "cost": total_cost }

	GameState.wallet -= total_cost
	GameState.wallet_changed.emit(GameState.wallet)
	GameState.bag[key] = int(GameState.bag.get(key, 0)) + count
	if AudioManager != null:
		AudioManager.play_sfx("item_pickup", 0.02, -2.0)
	if auto_save:
		GameState.save_game()
	item_purchased.emit(key, count, total_cost)
	_set_status("Purchased %dx %s for %s!" % [count, key.replace("_", " ").capitalize(), GameState.format_pokedollars(total_cost)], Color(0.54, 0.96, 0.68))
	_refresh_wallet_and_list()
	return { "ok": true, "item_id": key, "qty": count, "cost": total_cost, "owned": int(GameState.bag[key]) }


func apply_mint_to_party(party_index: int, mint_item_id: String, auto_save: bool = false) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	var res := GameState.apply_nature_mint(party_index, mint_item_id, auto_save)
	if bool(res.get("ok", false)):
		training_applied.emit("mint", party_index, res)
		_set_status("Applied %s! Stat nature updated." % mint_item_id.replace("_", " ").capitalize(), Color(0.54, 0.96, 0.68))
		_refresh_wallet_and_list()
	return res


func hyper_train_party_member(party_index: int, stat_key: String = "atk", use_gold_cap: bool = false, auto_save: bool = false) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	var res := GameState.apply_amber_bottle_cap(party_index, stat_key, use_gold_cap, auto_save)
	if bool(res.get("ok", false)):
		training_applied.emit("hyper_train", party_index, res)
		_set_status("Hyper Training complete! IV potential maxed to 31!", Color(1.0, 0.88, 0.44))
		_refresh_wallet_and_list()
	return res


func use_ability_capsule_on_party(party_index: int, target_ability: String = "", auto_save: bool = false) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	var res := GameState.apply_ability_capsule(party_index, target_ability, auto_save)
	if bool(res.get("ok", false)):
		training_applied.emit("ability_capsule", party_index, res)
		_set_status("Ability tuned to %s!" % str(res.get("new_ability", "")).replace("_", " ").capitalize(), Color(0.46, 0.94, 1.0))
		_refresh_wallet_and_list()
	return res


func select_tab(tab_idx: int, play_sfx: bool = true) -> void:
	active_tab = clampi(tab_idx, 0, TAB_LABELS.size() - 1)
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_tab_styles()
	_refresh_wallet_and_list()


func _set_status(txt: String, col: Color = Color("#D2C8B8")) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = txt
		_status_lbl.add_theme_color_override("font_color", col)


func _make_sb(bg: Color, border: Color, bw: int = 1, rad: int = 4, pad_h: int = 6, pad_v: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _build_ui() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	var title_font := ZoneBannerRibbon.get_title_font()
	var body_font := ZoneBannerRibbon.get_subtitle_font()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.07, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var frame := PanelContainer.new()
	frame.name = "RimwatchTrainingShopFrame"
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.custom_minimum_size = Vector2(360.0, 218.0)
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
	cc.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	frame.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(2.0, 12.0)
	bar.color = Color("#FFB84D")
	hdr.add_child(bar)

	var ttl := Label.new()
	ttl.text = "RIMWATCH SUPER TRAINING & MINTS"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.clip_text = true
	ttl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ttl.add_theme_font_override("font", title_font)
	ttl.add_theme_font_size_override("font_size", 9)
	ttl.add_theme_color_override("font_color", Color("#F5EFE6"))
	hdr.add_child(ttl)

	_wallet_lbl = Label.new()
	_wallet_lbl.add_theme_font_override("font", title_font)
	_wallet_lbl.add_theme_font_size_override("font_size", 8)
	_wallet_lbl.add_theme_color_override("font_color", Color("#FFD278"))
	hdr.add_child(_wallet_lbl)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 4)
	vb.add_child(tabs_row)

	_tab_btns.clear()
	for i in range(TAB_LABELS.size()):
		var tb := Button.new()
		tb.name = "ShopTab_%d" % i
		tb.text = TAB_LABELS[i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_font_override("font", title_font)
		tb.add_theme_font_size_override("font_size", 7)
		var cap_i := i
		tb.pressed.connect(func() -> void: select_tab(cap_i, true))
		tabs_row.add_child(tb)
		_tab_btns.append(tb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	vb.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	scroll.add_child(_list_box)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vb.add_child(foot)

	_status_lbl = Label.new()
	_status_lbl.text = "Tune competitive Battle Tower squads without endless grinding!"
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.clip_text = true
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.add_theme_font_override("font", body_font)
	_status_lbl.add_theme_font_size_override("font_size", 7)
	_status_lbl.add_theme_color_override("font_color", Color("#C9B99B"))
	foot.add_child(_status_lbl)

	_close_btn = Button.new()
	_close_btn.text = "CLOSE [ESC]"
	_close_btn.add_theme_font_override("font", title_font)
	_close_btn.add_theme_font_size_override("font_size", 7)
	_close_btn.add_theme_stylebox_override("normal", _make_sb(Color(0.16, 0.12, 0.14), Color("#C89B4B"), 1, 3, 6, 2))
	_close_btn.add_theme_stylebox_override("hover", _make_sb(Color(0.26, 0.18, 0.18), Color("#FFD278"), 1, 3, 6, 2))
	_close_btn.add_theme_stylebox_override("focus", _make_sb(Color(0.26, 0.18, 0.18), Color("#FFD278"), 1, 3, 6, 2))
	_close_btn.pressed.connect(close_shop)
	foot.add_child(_close_btn)


func _refresh_tab_styles() -> void:
	for i in range(_tab_btns.size()):
		var act := (i == active_tab)
		_tab_btns[i].add_theme_stylebox_override(
			"normal",
			_make_sb(Color(0.24, 0.18, 0.08) if act else Color(0.11, 0.12, 0.16), Color("#FFB84D") if act else Color("#7B6032"), 1, 3, 5, 2)
		)
		_tab_btns[i].add_theme_stylebox_override(
			"hover",
			_make_sb(Color(0.28, 0.21, 0.10), Color("#FFD278"), 1, 3, 5, 2)
		)
		_tab_btns[i].add_theme_stylebox_override(
			"focus",
			_make_sb(Color(0.28, 0.21, 0.10), Color("#FFD278"), 1, 3, 5, 2)
		)
		_tab_btns[i].add_theme_color_override("font_color", Color("#FFD278") if act else Color("#D2C8B8"))


func _refresh_wallet_and_list() -> void:
	if is_instance_valid(_wallet_lbl) and GameState != null:
		_wallet_lbl.text = GameState.format_pokedollars(GameState.wallet)
	if not is_instance_valid(_list_box):
		return
	for ch in _list_box.get_children():
		ch.queue_free()
	_buy_btns.clear()

	var title_font := ZoneBannerRibbon.get_title_font()
	var body_font := ZoneBannerRibbon.get_subtitle_font()
	var entries: Array = CATALOG.get(active_tab, []) as Array
	for raw_e in entries:
		var e: Dictionary = raw_e as Dictionary
		var iid := str(e["id"])
		var price := int(e["price"])
		var owned := int(GameState.bag.get(iid, 0)) if GameState != null else 0

		var row_pnl := PanelContainer.new()
		row_pnl.add_theme_stylebox_override("panel", _make_sb(Color(0.10, 0.112, 0.148, 0.94), Color(0.45, 0.38, 0.24, 0.65), 1, 3, 6, 3))
		_list_box.add_child(row_pnl)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		row_pnl.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)

		var n_lbl := Label.new()
		n_lbl.text = "%s  (Owned: %d)" % [str(e["name"]), owned]
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.clip_text = true
		n_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n_lbl.add_theme_font_override("font", title_font)
		n_lbl.add_theme_font_size_override("font_size", 7)
		n_lbl.add_theme_color_override("font_color", Color("#F5EFE6"))
		info.add_child(n_lbl)

		var d_lbl := Label.new()
		d_lbl.text = str(e["desc"])
		d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_lbl.custom_minimum_size = Vector2(40.0, 0.0)
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_override("font", body_font)
		d_lbl.add_theme_font_size_override("font_size", 6)
		d_lbl.add_theme_color_override("font_color", Color("#B8B0A0"))
		info.add_child(d_lbl)

		var buy_btn := Button.new()
		buy_btn.name = "BuyBtn_" + iid
		buy_btn.text = "BUY %s" % GameState.format_pokedollars(price)
		buy_btn.custom_minimum_size = Vector2(78.0, 18.0)
		buy_btn.add_theme_font_override("font", title_font)
		buy_btn.add_theme_font_size_override("font_size", 7)
		buy_btn.add_theme_stylebox_override("normal", _make_sb(Color(0.20, 0.15, 0.07), Color("#FFB84D"), 1, 3, 4, 2))
		buy_btn.add_theme_stylebox_override("hover", _make_sb(Color(0.30, 0.22, 0.10), Color("#FFE28A"), 1, 3, 4, 2))
		buy_btn.add_theme_stylebox_override("focus", _make_sb(Color(0.30, 0.22, 0.10), Color("#FFE28A"), 1, 3, 4, 2))
		var cap_id := iid
		var cap_name := str(e["name"])
		var cap_price := price
		var cap_btn := buy_btn
		buy_btn.pressed.connect(func() -> void:
			if is_instance_valid(_qty_modal):
				return
			if GameState != null and GameState.wallet < cap_price:
				buy_item(cap_id, 1, false)
				return
			var on_ok := func(qty: int) -> void:
				_qty_modal = null
				buy_item(cap_id, qty, false)
			_qty_modal = ShopQuantityModal.open_for(self, {
				"mode": "buy",
				"item_id": cap_id,
				"item_name": cap_name,
				"unit_price": cap_price,
				"owned": int(GameState.bag.get(cap_id, 0)) if GameState != null else 0,
				"on_confirm": on_ok,
			})
			_qty_modal.cancelled.connect(func() -> void:
				_qty_modal = null
				if is_instance_valid(cap_btn):
					cap_btn.call_deferred("grab_focus")
			)
		)
		hb.add_child(buy_btn)
		_buy_btns.append(buy_btn)

	var footer_btns: Array = []
	if is_instance_valid(_close_btn):
		footer_btns.append(_close_btn)
	UIFocusHelper.ensure_focus_mode_all(_tab_btns)
	UIFocusHelper.ensure_focus_mode_all(_buy_btns)
	UIFocusHelper.ensure_focus_mode_all(footer_btns)
	UIFocusHelper.wire_tab_bar_to_list(_tab_btns, _buy_btns, footer_btns, true, false)
	var focus_target: Control = _buy_btns[0] if not _buy_btns.is_empty() else (_tab_btns[active_tab] if active_tab < _tab_btns.size() else _close_btn)
	if is_instance_valid(focus_target):
		focus_target.call_deferred("grab_focus")
