class_name ArcadePrizePopup
extends CanvasLayer

## Gen 5 Paleo-Tech Amber Arcade Prize Exchange Counter (res://ui/arcade_prize_popup.gd).
## 3-Tab storm-glass terminal redeeming GameState.game_tokens:
##   - Tab 0 (RARE TMs):        ice_beam, flamethrower, thunderbolt, substitute, swords_dance
##   - Tab 1 (RARE RELICS):     life_orb, focus_sash, choice_scarf, amber_heart, leftovers
##   - Tab 2 (PRIZE CREATURES): rare Mesozoic species & early unfused ported Pokemon
##     (rolled with standard GameState shiny odds, sent to Party or AmberBox, Paleodex registered,
##      with AudioManager.play_jingle("catch_success") and play_cry()).
## Wired with UIFocusHelper and InputPromptPill for seamless keyboard & gamepad navigation.

signal prize_redeemed(tab_id: String, prize_id: String, token_cost: int, result: Dictionary)
signal redemption_failed(prize_id: String, reason: String)
signal tab_changed(tab_index: int)
signal closed

const COLOR_OBSIDIAN: Color = Color("#1A1B20")
const COLOR_CARD: Color = Color("#14151B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_CYAN: Color = Color("#C89B4B")
const COLOR_EMERALD: Color = Color(0.38, 0.88, 0.56, 1.0)
const COLOR_RED: Color = Color(0.92, 0.36, 0.38, 1.0)

const TAB_DEFS: Array[Dictionary] = [
	{ "id": "tms",       "label": "RARE TMs",        "accent": Color("#F4A236") },
	{ "id": "relics",    "label": "RARE RELICS",     "accent": Color("#D99B44") },
	{ "id": "creatures", "label": "PRIZE CREATURES", "accent": Color("#66C884") },
]

const TM_PRIZES: Array[Dictionary] = [
	{ "id": "tm_ice_beam",     "move_id": "ice_beam",     "name": "TM16 Ice Beam",     "tokens": 1500 },
	{ "id": "tm_flamethrower", "move_id": "flamethrower", "name": "TM17 Flamethrower", "tokens": 1500 },
	{ "id": "tm_thunderbolt",  "move_id": "thunderbolt",  "name": "TM18 Thunderbolt",  "tokens": 1500 },
	{ "id": "tm_substitute",   "move_id": "substitute",   "name": "TM10 Substitute",   "tokens": 1200 },
	{ "id": "tm_swords_dance", "move_id": "swords_dance", "name": "TM19 Swords Dance", "tokens": 1400 },
]

const RELIC_PRIZES: Array[Dictionary] = [
	{ "id": "life_orb",     "name": "Life Orb (Volatile Core)",     "tokens": 2000 },
	{ "id": "focus_sash",   "name": "Focus Sash (Stasis Ribbon)",   "tokens": 1200 },
	{ "id": "choice_scarf", "name": "Choice Scarf (Chrono Streamer)", "tokens": 2200 },
	{ "id": "amber_heart",  "name": "Amber Heart",                  "tokens": 1800 },
	{ "id": "leftovers",    "name": "Leftovers (Amber Siphon)",     "tokens": 1600 },
]

const CREATURE_PRIZES: Array[Dictionary] = [
	{ "species_id": "pteravolt",  "name": "Pteravolt",  "era": "MESOZOIC", "tokens": 1800, "level": 20, "blurb": "High-speed Electric/Flying storm-front striker." },
	{ "species_id": "spinosurge", "name": "Spinosurge", "era": "MESOZOIC", "tokens": 2800, "level": 24, "blurb": "Rare Cretaceous Water/Dragon hydro-sail predator." },
	{ "species_id": "cryodon",    "name": "Cryodon",    "era": "MESOZOIC", "tokens": 2500, "level": 22, "blurb": "Frost-plated Ice/Steel guardian from deep trenches." },
	{ "species_id": "lapras",     "name": "Lapras",     "era": "PORTED",   "tokens": 3000, "level": 24, "blurb": "Early-access unfused Water/Ice ocean voyager." },
	{ "species_id": "scizor",     "name": "Scizor",     "era": "PORTED",   "tokens": 3500, "level": 26, "blurb": "Early-access unfused Bug/Steel Technician ace." },
	{ "species_id": "dragonite",  "name": "Dragonite",  "era": "PORTED",   "tokens": 5500, "level": 30, "blurb": "Apex Arcade grand prize — unfused Dragon/Flying titan." },
]

@export var pixel_font: Font
@export var auto_save_on_redeem: bool = true

var active_tab: int = 0

var _root: Control = null
var _panel: PanelContainer = null
var _tokens_lbl: Label = null
var _tab_buttons: Array[Button] = []
var _list_box: VBoxContainer = null
var _item_buttons: Array[Button] = []
var _detail_title: Label = null
var _detail_body: Label = null
var _preview_sprite: TextureRect = null
var _status_lbl: Label = null
var _close_btn: Button = null
var _selected_index: int = 0


func _init(start_tab: int = 0, font: Font = null) -> void:
	active_tab = clampi(start_tab, 0, TAB_DEFS.size() - 1)
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	if GameState != null and not GameState.tokens_changed.is_connected(_on_tokens_changed):
		GameState.tokens_changed.connect(_on_tokens_changed)
	select_tab(active_tab, false)
	_refresh_token_header()
	_play_open_tween()


func _exit_tree() -> void:
	if GameState != null and GameState.tokens_changed.is_connected(_on_tokens_changed):
		GameState.tokens_changed.disconnect(_on_tokens_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_Q:
				get_viewport().set_input_as_handled()
				select_tab((active_tab - 1 + TAB_DEFS.size()) % TAB_DEFS.size())
				return
			if k.keycode == KEY_E:
				get_viewport().set_input_as_handled()
				select_tab((active_tab + 1) % TAB_DEFS.size())
				return
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			if jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
				get_viewport().set_input_as_handled()
				select_tab((active_tab - 1 + TAB_DEFS.size()) % TAB_DEFS.size())
				return
			if jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				get_viewport().set_input_as_handled()
				select_tab((active_tab + 1) % TAB_DEFS.size())
				return


func select_tab(tab_idx: int, play_sfx: bool = true) -> void:
	active_tab = clampi(tab_idx, 0, TAB_DEFS.size() - 1)
	_selected_index = 0
	if play_sfx and AudioManager != null:
		AudioManager.play_ui_sfx("cursor", -2.0)
	_update_tab_styles()
	_rebuild_prize_list()
	tab_changed.emit(active_tab)


func get_active_catalog() -> Array[Dictionary]:
	match active_tab:
		0:
			return TM_PRIZES
		1:
			return RELIC_PRIZES
		_:
			return CREATURE_PRIZES


func redeem_prize(index: int, force_shiny: bool = false) -> Dictionary:
	var catalog := get_active_catalog()
	if index < 0 or index >= catalog.size():
		return { "ok": false, "reason": "invalid_index" }
	var entry: Dictionary = catalog[index]
	var tab_id: String = str(TAB_DEFS[active_tab]["id"])
	var token_cost: int = int(entry.get("tokens", 0))
	var prize_id: String = str(entry.get("id", entry.get("species_id", "")))

	# Guard reusable TMs against accidental duplicate purchase
	if tab_id == "tms" and (GameState.has_tm(prize_id) or int(GameState.bag.get(prize_id, 0)) > 0):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel")
		_set_status("You already own %s (TMs are reusable)!" % str(entry["name"]), COLOR_AMBER)
		redemption_failed.emit(prize_id, "already_owned")
		return { "ok": false, "reason": "already_owned" }

	if not GameState.spend_tokens(token_cost, false):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel")
		_set_status("NEED %d TOKENS! (Have %d)" % [token_cost, GameState.game_tokens], COLOR_RED)
		redemption_failed.emit(prize_id, "insufficient_tokens")
		return { "ok": false, "reason": "insufficient_tokens" }

	var outcome: Dictionary = { "ok": true, "tab_id": tab_id, "prize_id": prize_id, "tokens_spent": token_cost }

	match tab_id:
		"tms":
			GameState.grant_tm(prize_id, "arcade", "", auto_save_on_redeem)
			if AudioManager != null:
				AudioManager.play_jingle("item_get")
			_set_status("REDEEMED %s! Stored in Bag -> TMs." % str(entry["name"]).to_upper(), COLOR_CYAN)

		"relics":
			GameState.bag[prize_id] = int(GameState.bag.get(prize_id, 0)) + 1
			if auto_save_on_redeem:
				GameState.save_game()
			if AudioManager != null:
				AudioManager.play_jingle("item_get")
			_set_status("REDEEMED %s! Stored in Bag -> Relics." % str(entry["name"]).to_upper(), COLOR_AMBER)

		"creatures":
			var sp_id: String = str(entry["species_id"]).strip_edges().to_lower()
			var base_lv: int = int(entry.get("level", 20))
			var lv: int = clampi(maxi(base_lv, GameState.get_current_level_cap() - 6), base_lv, 50)
			var mon: Dictionary = GameState.create_creature(sp_id, lv)
			var rolled_shiny: bool = force_shiny or GameState.roll_is_shiny()
			mon["is_shiny"] = rolled_shiny
			mon["moves"] = GameState.get_default_moves_for_level(sp_id, lv)
			mon["origin_zone"] = "amber_arcade"
			var add_res: Dictionary = GameState.add_caught_creature(mon, auto_save_on_redeem)
			if not bool(add_res.get("ok", false)):
				# Refund tokens cleanly if storage failed!
				GameState.add_tokens(token_cost, false)
				if AudioManager != null:
					AudioManager.play_sfx("ui_cancel")
				_set_status("Could not store %s! Tokens refunded." % str(entry["name"]).to_upper(), COLOR_RED)
				redemption_failed.emit(prize_id, str(add_res.get("reason", "storage_error")))
				return { "ok": false, "reason": str(add_res.get("reason", "storage_error")) }
			var dest: String = str(add_res.get("destination", "party"))
			outcome["creature"] = mon
			outcome["destination"] = dest
			outcome["is_shiny"] = rolled_shiny
			if AudioManager != null:
				AudioManager.play_jingle("catch_success")
				AudioManager.play_cry(sp_id, 1.04 if rolled_shiny else 1.0)
			var dest_lbl := "PARTY" if dest == "party" else "AMBERBOX"
			var shiny_prefix := "★SHINY " if rolled_shiny else ""
			_set_status("CLAIMED %s%s (Lv.%d) -> %s!" % [shiny_prefix, str(entry["name"]).to_upper(), lv, dest_lbl], COLOR_EMERALD)

	_refresh_token_header()
	_rebuild_prize_list(index)
	prize_redeemed.emit(tab_id, prize_id, token_cost, outcome)
	return outcome


func close() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	closed.emit()
	queue_free()


func _on_tokens_changed(_new_total: int) -> void:
	_refresh_token_header()


func _refresh_token_header() -> void:
	if is_instance_valid(_tokens_lbl):
		_tokens_lbl.text = "◆ TOKENS: %d" % GameState.game_tokens


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _update_tab_styles() -> void:
	for i in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		if not is_instance_valid(btn):
			continue
		var accent: Color = TAB_DEFS[i]["accent"] as Color
		var is_sel: bool = (i == active_tab)
		var bg: Color = accent.darkened(0.68) if is_sel else COLOR_CARD
		btn.add_theme_stylebox_override("normal", _make_box(bg, accent if is_sel else accent.darkened(0.55), 2 if is_sel else 1, 3))
		btn.add_theme_color_override("font_color", Color.WHITE if is_sel else Color(0.70, 0.78, 0.86))


func _rebuild_prize_list(preferred_focus: int = 0) -> void:
	if not is_instance_valid(_list_box):
		return
	for ch in _list_box.get_children():
		_list_box.remove_child(ch)
		ch.queue_free()
	_item_buttons.clear()

	var catalog := get_active_catalog()
	var tab_id: String = str(TAB_DEFS[active_tab]["id"])
	var accent: Color = TAB_DEFS[active_tab]["accent"] as Color

	for i in range(catalog.size()):
		var entry: Dictionary = catalog[i]
		var cost: int = int(entry.get("tokens", 0))
		var label_name: String = str(entry.get("name", ""))
		var suffix := ""
		if tab_id == "tms":
			if GameState.has_tm(str(entry["id"])) or int(GameState.bag.get(str(entry["id"]), 0)) > 0:
				suffix = " [OWNED]"
		elif tab_id == "relics":
			var owned_qty: int = int(GameState.bag.get(str(entry["id"]), 0))
			if owned_qty > 0:
				suffix = " (x%d)" % owned_qty
		else:
			suffix = " [%s]" % str(entry.get("era", "RARE"))

		var btn := Button.new()
		btn.name = "PrizeBtn_%d" % i
		btn.custom_minimum_size = Vector2(0.0, 20.0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = " %s%s   —   %d TKN" % [label_name, suffix, cost]
		_style_button(btn, COLOR_CARD, accent)
		var can_afford: bool = GameState.game_tokens >= cost
		if tab_id == "tms" and (GameState.has_tm(str(entry["id"])) or int(GameState.bag.get(str(entry["id"]), 0)) > 0):
			btn.modulate = Color(0.68, 0.82, 0.88, 0.85)
		elif not can_afford:
			btn.modulate = Color(0.72, 0.74, 0.80, 0.82)

		var captured_i := i
		btn.pressed.connect(func() -> void: redeem_prize(captured_i))
		btn.focus_entered.connect(func() -> void: _inspect_entry(captured_i))
		btn.mouse_entered.connect(func() -> void: _inspect_entry(captured_i))
		_list_box.add_child(btn)
		_item_buttons.append(btn)

	var tabs_ctrl: Array[Control] = []
	for tb in _tab_buttons:
		tabs_ctrl.append(tb)
	var items_ctrl: Array[Control] = []
	for ib in _item_buttons:
		items_ctrl.append(ib)
	var foot_ctrl: Array[Control] = []
	if is_instance_valid(_close_btn):
		foot_ctrl.append(_close_btn)

	UIFocusHelper.ensure_focus_mode_all(tabs_ctrl)
	UIFocusHelper.ensure_focus_mode_all(items_ctrl)
	UIFocusHelper.wire_tab_bar_to_list(tabs_ctrl, items_ctrl, foot_ctrl, true, true)
	UIFocusHelper.focus_first_valid(items_ctrl, clampi(preferred_focus, 0, maxi(0, items_ctrl.size() - 1)))
	_inspect_entry(clampi(preferred_focus, 0, maxi(0, catalog.size() - 1)))


func _inspect_entry(idx: int) -> void:
	var catalog := get_active_catalog()
	if idx < 0 or idx >= catalog.size():
		return
	_selected_index = idx
	var entry: Dictionary = catalog[idx]
	var tab_id: String = str(TAB_DEFS[active_tab]["id"])

	if is_instance_valid(_detail_title):
		_detail_title.text = str(entry.get("name", "")).to_upper()

	if is_instance_valid(_preview_sprite):
		_preview_sprite.visible = (tab_id == "creatures")
		if tab_id == "creatures":
			var preview_mon: Dictionary = {
				"species_id": str(entry["species_id"]),
				"is_fused": false,
			}
			FusionSpriteBuilder.apply_creature_visual(_preview_sprite, preview_mon)

	if not is_instance_valid(_detail_body):
		return

	match tab_id:
		"tms":
			var mv: MoveVFXData = MoveDatabase.get_move(str(entry["move_id"]))
			if mv != null:
				var cat_str := "PHYSICAL" if mv.category == MoveVFXData.Category.PHYSICAL else ("SPECIAL" if mv.category == MoveVFXData.Category.SPECIAL else "STATUS")
				_detail_body.text = "Type: %s | %s\nPower: %d | CD: %.1fs\nCost: %d Tokens\nReusable Technical Machine." % [
					mv.element_type.to_upper(), cat_str, mv.power, mv.cooldown, int(entry["tokens"])
				]
			else:
				_detail_body.text = "Rare Arcade Technical Machine.\nCost: %d Tokens." % int(entry["tokens"])

		"relics":
			var r_data: Dictionary = RelicManager.get_relic_data(str(entry["id"]))
			var desc: String = str(r_data.get("desc", "Competitive Paleo-Tech Held Relic."))
			_detail_body.text = "%s\n\nCost: %d Tokens\nOwned: x%d" % [
				desc, int(entry["tokens"]), int(GameState.bag.get(str(entry["id"]), 0))
			]

		"creatures":
			var sp_id: String = str(entry["species_id"])
			var owned_dex: bool = bool(GameState.paleodex.get(sp_id, {}).get("caught", false))
			var dex_tag := "PALEODEX: REGISTERED" if owned_dex else "PALEODEX: NEW SPECIES"
			_detail_body.text = "%s\nOrigin: %s | Lv.%d+\nCost: %d Tokens\n%s\nRumors say rare prismatic specimens occasionally appear!" % [
				str(entry.get("blurb", "")),
				str(entry.get("era", "RARE")),
				int(entry.get("level", 20)),
				int(entry["tokens"]),
				dex_tag,
			]


func _play_open_tween() -> void:
	if not is_instance_valid(_panel):
		return
	_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_SINE)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "ArcadePrizeRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.03, 0.05, 0.76)
	_root.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "ArcadePrizePanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(362.0, 218.0)
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title := Label.new()
	title.text = "AMBER ARCADE — PRIZE EXCHANGE TERMINAL"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, COLOR_AMBER)
	header.add_child(title)

	_tokens_lbl = Label.new()
	_tokens_lbl.name = "TokensHeaderLabel"
	_tokens_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_tokens_lbl, 8, COLOR_AMBER)
	header.add_child(_tokens_lbl)

	# Tab Row
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	vbox.add_child(tab_row)
	_tab_buttons.clear()
	for i in range(TAB_DEFS.size()):
		var tb := Button.new()
		tb.name = "Tab_%s" % str(TAB_DEFS[i]["id"])
		tb.text = str(TAB_DEFS[i]["label"])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0.0, 18.0)
		_style_button(tb, COLOR_CARD, TAB_DEFS[i]["accent"] as Color)
		var ci := i
		tb.pressed.connect(func() -> void: select_tab(ci))
		tab_row.add_child(tb)
		_tab_buttons.append(tb)

	# Body Split: Prize List (left) + Holo Inspector (right)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	vbox.add_child(body)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.45
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	body.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	scroll.add_child(_list_box)

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 1.0
	detail_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 5, Color("#8C6239")))
	body.add_child(detail_panel)

	var d_vbox := VBoxContainer.new()
	d_vbox.add_theme_constant_override("separation", 4)
	detail_panel.add_child(d_vbox)

	_detail_title = Label.new()
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_detail_title, 7, COLOR_AMBER)
	d_vbox.add_child(_detail_title)

	_preview_sprite = TextureRect.new()
	_preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_sprite.custom_minimum_size = Vector2(52.0, 52.0)
	_preview_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_sprite.visible = false
	d_vbox.add_child(_preview_sprite)

	_detail_body = Label.new()
	_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_detail_body, 6, Color(0.84, 0.90, 0.96))
	d_vbox.add_child(_detail_body)

	# Status Line
	_status_lbl = Label.new()
	_status_lbl.name = "StatusLabel"
	_status_lbl.text = "Redeem Game Tokens for TMs, Held Relics, or Rare Creatures."
	_style_label(_status_lbl, 6, Color("#E5D6B8"))
	vbox.add_child(_status_lbl)

	# Footer
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	vbox.add_child(footer)

	var claim_pill := InputPromptPill.new()
	claim_pill.configure("ui_accept", "CLAIM", COLOR_AMBER, "ENTER", "A", true, pixel_font)
	footer.add_child(claim_pill)

	var tab_pill := InputPromptPill.new()
	tab_pill.configure("", "TAB", COLOR_CYAN, "Q/E", "LB/RB", true, pixel_font)
	footer.add_child(tab_pill)

	var back_pill := InputPromptPill.new()
	back_pill.configure("ui_cancel", "EXIT", COLOR_CYAN, "ESC", "B", true, pixel_font)
	footer.add_child(back_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	_close_btn = Button.new()
	_close_btn.name = "CloseButton"
	_close_btn.text = "CLOSE"
	_close_btn.custom_minimum_size = Vector2(56.0, 16.0)
	_style_button(_close_btn, Color("#361B1D"), Color("#A84E4E"))
	_close_btn.pressed.connect(close)
	footer.add_child(_close_btn)


func _style_label(lbl: Label, size: int, col: Color) -> void:
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	btn.add_theme_color_override("font_hover_color", COLOR_AMBER)
	btn.add_theme_color_override("font_focus_color", COLOR_AMBER)
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box(bg, border.darkened(0.35), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.10), COLOR_AMBER, 2, 3))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.14), COLOR_CYAN, 2, 3))
	btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.14), COLOR_AMBER, 2, 3))


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb
