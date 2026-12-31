class_name BagPopup
extends CanvasLayer

## Dedicated Pokémon B2W2 × Octopath Traveler 7-Pocket HD-2D Field Satchel (res://ui/bag_popup.gd).
## Pockets (switch via [A]/[D], Left/Right, LB/RB, or click):
##  0. MEDICINE     - Potions, Revives, Amber-Nectar, Vitamins, EV Berries, Nature Mints, Ability items
##  1. BALLS        - Canonical Poké Balls with live catch % & Catch Telemetry in wild battles
##  2. BERRIES      - Mesozoic Berries, Sweet Amber-Honey, Spiced Honey Bait, Rich Volcanic Mulch
##  3. RELICS       - Held Relics (Primal/Tech/Weather Relics) & Evolution Relics
##  4. FOSSILS & TM - Ancient Fossils & Reusable TMs (∞)
##  5. KEY ITEMS    - Paleo-Rods, Amber-Gourd Pail, Rig Gear, Charms & Cases (with Register Key Item)
##  6. TREASURES    - Fossilized Sap Chunks & sellable treasures
##
## Features:
##   - Chamfered 9-slice carved-basalt (#1A1B20), aged-bronze (#8C6239), & amber (#F4A236) framing
##   - Per-pocket signature accent colors on active tab rims, header strip, & pedestal spotlight
##   - Custom dark-basalt + aged-bronze scrollbar (zero default Godot grey bar)
##   - Animated pixel cursor arrow (▶), aligned Catch % & quantity pills on the left list
##   - Right Inspector: Pedestal Spotlight Stage, useful metadata tags (RATE / OWNED), compact
##     flavor card, Live Catch Telemetry (segmented odds bar + modifier pills) or Item Details,
##     and beveled amber CTA with [E] keybind badge
##   - Solid opaque #1A1B20 basalt footer bar blocking all Battle HUD bleed-through

const DexArt := preload("res://ui/paleodex_art.gd")

signal closed
signal item_used(item_id: String, party_index: int)
signal ball_throw_requested(ball_id: String)

@export var pixel_font: Font

const POCKETS: Array[String] = [
	"MEDICINE",
	"BALLS",
	"BERRIES",
	"RELICS",
	"FOSSILS",
	"KEY ITEMS",
	"TREASURES",
]

const POCKET_META: Array[Dictionary] = [
	{ "short": "MEDS",    "title": "MEDICINE",      "icon": "medicine",  "accent": Color("#48C87A") },
	{ "short": "BALLS",   "title": "POKEBALLS",     "icon": "orbs",      "accent": Color("#E8603C") },
	{ "short": "BERRIES", "title": "BERRIES & SAP", "icon": "berries",   "accent": Color("#38C8B8") },
	{ "short": "RELICS",  "title": "HELD RELICS",   "icon": "relics",    "accent": Color("#F4B83A") },
	{ "short": "TM/FOS",  "title": "FOSSILS & TMS", "icon": "fossils",   "accent": Color("#54B4E8") },
	{ "short": "KEY",     "title": "KEY ITEMS",     "icon": "key_items", "accent": Color("#F6C844") },
	{ "short": "LOOT",    "title": "TREASURES",     "icon": "treasures", "accent": Color("#E49A3E") },
]

var active_pocket: int = 0
var selected_party_index: int = 0
var selected_item_index: int = 0
var in_battle_mode: bool = false
var battle_can_catch: bool = false
var battle_medicine_allowed: bool = true
var battle_medicine_uses_left: int = -1 # -1 = unlimited (overworld); >= 0 = remaining uses in current battle
var battle_medicine_cap: int = 3
var battle_medicine_cooldown_left: float = 0.0
var battle_medicine_block_reason: String = ""
var battle_catch_chance_provider: Callable = Callable()
var battle_catch_info_provider: Callable = Callable()
var battle_pp_restore_check: Callable = Callable()
var battle_target_info: Dictionary = {}

var _shell_panel: PanelContainer = null
var _header_strip: PanelContainer = null
var _header_accent_bar: ColorRect = null
var _bag_icon_rect: TextureRect = null
var _pocket_title_lbl: Label = null
var _pocket_count_badge: PanelContainer = null
var _pocket_count_lbl: Label = null
var _pocket_btns: Array[Button] = []
var _pocket_btn_labels: Array[Label] = []
var _pocket_btn_bars: Array[ColorRect] = []
var _top_sep: ColorRect = null

var _list_scroll: ScrollContainer = null
var _list_box: VBoxContainer = null
var _item_buttons: Array[Button] = []
var _item_arrows: Array[Label] = []
var _item_bars: Array[ColorRect] = []
var _item_names: Array[Label] = []
var _item_qty_panels: Array[PanelContainer] = []
var _item_qty_labels: Array[Label] = []
var _current_items: Array[Dictionary] = []

var _detail_panel: PanelContainer = null
var _pedestal_panel: PanelContainer = null
var _pedestal_backdrop: Control = null
var _preview_icon_wrap: Control = null
var _preview_icon: TextureRect = null
var _preview_name_lbl: Label = null
var _meta_tags_row: HBoxContainer = null
var _preview_cat_lbl: Label = null
var _preview_qty_lbl: Label = null
var _preview_sub_lbl: Label = null
var _preview_desc_lbl: Label = null
var _telemetry_panel: PanelContainer = null
var _telemetry_vbox: VBoxContainer = null
var _action_box: VBoxContainer = null
var _feedback_lbl: Label = null
var _footer_bar: PanelContainer = null

var _party_drawer_panel: PanelContainer = null
var _party_drawer_title: Label = null
var _party_drawer_list: VBoxContainer = null
var _party_target_mode: String = "" # "" | "use" | "give"
var _party_target_item: Dictionary = {}
var _drawer_tween: Tween = null
var _busy: bool = false

var _primary_action_btn: Button = null
var _drawer_buttons: Array[Button] = []
var _drawer_sel_idx: int = 0
var _active_accent: Color = Color("#F4A236")
var _active_catch_pct: int = 0
var _active_catch_col: Color = Color("#F4A236")

# Cached row StyleBoxes + integer animation state (prevents Bag scroll/cursor layout thrashing & jitter!)
var _row_sb_sel: StyleBox = null
var _row_sb_norm: StyleBox = null
var _row_sb_hover: StyleBox = null
var _pill_sb_sel: StyleBox = null
var _pill_sb_norm: StyleBox = null
var _last_arrow_bob_px: int = 0
var _last_icon_bob_px: int = 0
var _updating_selection: bool = false


func _ready() -> void:
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 78
	if not in_battle_mode:
		MesozoicUIStyle.push_modal_overlay(self)
	if process_mode == Node.PROCESS_MODE_INHERIT:
		process_mode = Node.PROCESS_MODE_WHEN_PAUSED if in_battle_mode else Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	_ensure_cached_row_styles()
	_build_ui()
	_refresh_all()


func _ensure_cached_row_styles() -> void:
	if _row_sb_sel != null:
		return
	var sel_bg := Color("#2B2114")
	var norm_bg := Color("#16171F")
	var sel_bd := MesozoicUIStyle.COL_AMBER_GOLD
	var norm_bd := Color("#4A3724")
	_row_sb_sel = MesozoicUIStyle.make_chamfered_card_9slice(sel_bg, sel_bd, 2, 1, 1, false)
	_row_sb_norm = MesozoicUIStyle.make_chamfered_card_9slice(norm_bg, norm_bd, 2, 1, 1, true)
	_row_sb_hover = MesozoicUIStyle.make_chamfered_card_9slice(Color("#322618"), MesozoicUIStyle.COL_AMBER_BRIGHT, 2, 1, 1, false)
	_pill_sb_sel = _make_micro_pill_style(Color("#261B10"), MesozoicUIStyle.COL_AMBER_GOLD)
	_pill_sb_norm = _make_micro_pill_style(Color("#111218"), Color("#4F3B27"))


func _process(_delta: float) -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	# Crisp integer-pixel bob on active list row's cursor arrow (▶) — zero sub-pixel shimmer!
	var arr_px: int = int(round(sin(t * 5.2)))
	if arr_px != _last_arrow_bob_px:
		_last_arrow_bob_px = arr_px
		if selected_item_index >= 0 and selected_item_index < _item_arrows.size():
			var arr := _item_arrows[selected_item_index]
			if is_instance_valid(arr):
				arr.position.x = float(arr_px)
	# Crisp integer-pixel levitation float on the featured item sprite above the spotlight pedestal
	var ico_px: int = int(round(sin(t * 2.6)))
	if ico_px != _last_icon_bob_px:
		_last_icon_bob_px = ico_px
		if is_instance_valid(_preview_icon):
			_preview_icon.position.y = 4.0 + float(ico_px)


func _input(event: InputEvent) -> void:
	if not visible or _busy:
		return
	if event.is_action_pressed("ui_cancel"):
		var vp_c := get_viewport()
		if vp_c != null:
			vp_c.set_input_as_handled()
		if not _party_target_mode.is_empty():
			_close_party_target_drawer()
			return
		close_popup()
		return
	if not _party_target_mode.is_empty():
		_handle_drawer_input(event)
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_Q, KEY_A, KEY_LEFT:
					var vp1 := get_viewport()
					if vp1 != null:
						vp1.set_input_as_handled()
					set_pocket((active_pocket - 1 + POCKETS.size()) % POCKETS.size())
					return
				KEY_D, KEY_RIGHT, KEY_TAB:
					var vp2 := get_viewport()
					if vp2 != null:
						vp2.set_input_as_handled()
					set_pocket((active_pocket + 1) % POCKETS.size())
					return
				KEY_W, KEY_UP:
					var vp3 := get_viewport()
					if vp3 != null:
						vp3.set_input_as_handled()
					_step_item_selection(-1)
					return
				KEY_S, KEY_DOWN:
					var vp4 := get_viewport()
					if vp4 != null:
						vp4.set_input_as_handled()
					_step_item_selection(1)
					return
				KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					if is_instance_valid(_primary_action_btn) and not _primary_action_btn.disabled:
						var vp5 := get_viewport()
						if vp5 != null:
							vp5.set_input_as_handled()
						_primary_action_btn.pressed.emit()
						return
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			var vp_j := get_viewport()
			match jb.button_index:
				JOY_BUTTON_B:
					if vp_j != null:
						vp_j.set_input_as_handled()
					close_popup()
				JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT:
					if vp_j != null:
						vp_j.set_input_as_handled()
					set_pocket((active_pocket - 1 + POCKETS.size()) % POCKETS.size())
				JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT:
					if vp_j != null:
						vp_j.set_input_as_handled()
					set_pocket((active_pocket + 1) % POCKETS.size())
				JOY_BUTTON_DPAD_UP:
					if vp_j != null:
						vp_j.set_input_as_handled()
					_step_item_selection(-1)
				JOY_BUTTON_DPAD_DOWN:
					if vp_j != null:
						vp_j.set_input_as_handled()
					_step_item_selection(1)
				JOY_BUTTON_A:
					if is_instance_valid(_primary_action_btn) and not _primary_action_btn.disabled:
						if vp_j != null:
							vp_j.set_input_as_handled()
						_primary_action_btn.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	# All keyboard/joypad navigation is handled deterministically in _input() to prevent
	# Godot's built-in Control focus system from double-stepping & fighting ScrollContainer!
	pass


func _ensure_selected_row_visible() -> void:
	if not is_instance_valid(_list_scroll) or selected_item_index < 0 or selected_item_index >= _item_buttons.size():
		return
	var btn := _item_buttons[selected_item_index]
	if not is_instance_valid(btn):
		return
	var row_h: float = maxf(18.0, btn.size.y)
	var row_top: float = btn.position.y if btn.position.y > 0.0 or selected_item_index == 0 else float(selected_item_index) * (row_h + 2.0)
	var row_bot: float = row_top + row_h
	var view_h: float = maxf(36.0, _list_scroll.size.y)
	var cur_scroll: float = float(_list_scroll.scroll_vertical)
	if row_top < cur_scroll:
		_list_scroll.scroll_vertical = int(floor(row_top))
	elif row_bot > cur_scroll + view_h:
		_list_scroll.scroll_vertical = int(ceil(row_bot - view_h))


func select_item(idx: int) -> void:
	if _current_items.is_empty():
		return
	_updating_selection = true
	selected_item_index = clampi(idx, 0, _current_items.size() - 1)
	_update_item_selection_visuals()
	_refresh_selected_preview()
	if selected_item_index >= 0 and selected_item_index < _item_buttons.size() and is_instance_valid(_item_buttons[selected_item_index]):
		_item_buttons[selected_item_index].grab_focus()
	_ensure_selected_row_visible()
	_updating_selection = false


func _step_item_selection(delta: int) -> void:
	if _current_items.is_empty():
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	select_item(posmod(selected_item_index + delta, _current_items.size()))


func _handle_drawer_input(event: InputEvent) -> void:
	if _drawer_buttons.is_empty():
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_W, KEY_UP:
					get_viewport().set_input_as_handled()
					_drawer_sel_idx = posmod(_drawer_sel_idx - 1, _drawer_buttons.size())
					_drawer_buttons[_drawer_sel_idx].grab_focus()
				KEY_S, KEY_DOWN:
					get_viewport().set_input_as_handled()
					_drawer_sel_idx = posmod(_drawer_sel_idx + 1, _drawer_buttons.size())
					_drawer_buttons[_drawer_sel_idx].grab_focus()
				KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					get_viewport().set_input_as_handled()
					if _drawer_sel_idx >= 0 and _drawer_sel_idx < _drawer_buttons.size():
						_drawer_buttons[_drawer_sel_idx].pressed.emit()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					_close_party_target_drawer()
				JOY_BUTTON_DPAD_UP:
					get_viewport().set_input_as_handled()
					_drawer_sel_idx = posmod(_drawer_sel_idx - 1, _drawer_buttons.size())
					_drawer_buttons[_drawer_sel_idx].grab_focus()
				JOY_BUTTON_DPAD_DOWN:
					get_viewport().set_input_as_handled()
					_drawer_sel_idx = posmod(_drawer_sel_idx + 1, _drawer_buttons.size())
					_drawer_buttons[_drawer_sel_idx].grab_focus()
				JOY_BUTTON_A:
					get_viewport().set_input_as_handled()
					if _drawer_sel_idx >= 0 and _drawer_sel_idx < _drawer_buttons.size():
						_drawer_buttons[_drawer_sel_idx].pressed.emit()


func set_pocket(idx: int) -> void:
	active_pocket = clampi(idx, 0, POCKETS.size() - 1)
	selected_item_index = 0
	_close_party_target_drawer()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func close_popup() -> void:
	if is_instance_valid(_drawer_tween):
		_drawer_tween.kill()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func _get_pocket_accent(pocket_idx: int) -> Color:
	var ci := clampi(pocket_idx, 0, POCKET_META.size() - 1)
	return POCKET_META[ci].get("accent", MesozoicUIStyle.COL_AMBER_GOLD) as Color


func _build_ui() -> void:
	var root := Control.new()
	root.name = "BagUIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_theme(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	# Full modal scrim (0.86 opacity so Battle HUD stays muted cleanly behind shell)
	MesozoicUIStyle.attach_modal_scrim(root, self, 0.86)

	# 1. Main Chamfered 9-Slice Carved-Basalt & Aged-Bronze Field Satchel Window (x: 6..378, y: 9..219 — flush above y=220 solid footer!)
	_shell_panel = PanelContainer.new()
	_shell_panel.name = "BagMainShell"
	_shell_panel.position = Vector2(6.0, 9.0)
	_shell_panel.size = Vector2(372.0, 210.0)
	_shell_panel.clip_contents = true
	_shell_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shell_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(7, 5, false))
	root.add_child(_shell_panel)

	var main_vb := VBoxContainer.new()
	main_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vb.add_theme_constant_override("separation", 4)
	_shell_panel.add_child(main_vb)

	# 2. Pocket-Themed Header Strip (accented top banner with Bag icon, Pocket Title, Item Count, & BACK [ESC])
	_header_strip = PanelContainer.new()
	_header_strip.name = "BagHeaderStrip"
	_header_strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_header_strip.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#15161C"), Color("#8C6239"), 6, 3, 3, false)
	)
	main_vb.add_child(_header_strip)

	var hdr_wrap := VBoxContainer.new()
	hdr_wrap.add_theme_constant_override("separation", 2)
	_header_strip.add_child(hdr_wrap)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	hdr_wrap.add_child(hdr)

	_bag_icon_rect = TextureRect.new()
	_bag_icon_rect.name = "BagHeaderIcon"
	_bag_icon_rect.texture = HD2DMenuIcons.get_menu_icon("bag", MesozoicUIStyle.COL_AMBER_GOLD)
	_bag_icon_rect.custom_minimum_size = Vector2(11.0, 11.0)
	_bag_icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bag_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bag_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bag_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(_bag_icon_rect)

	_pocket_title_lbl = Label.new()
	_pocket_title_lbl.name = "BagPocketTitleLabel"
	_pocket_title_lbl.text = "BAG  —  MEDICINE"
	_pocket_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_pocket_title_lbl, 8, MesozoicUIStyle.COL_AMBER_GOLD)
	hdr.add_child(_pocket_title_lbl)

	_pocket_count_badge = PanelContainer.new()
	_pocket_count_badge.name = "PocketCountBadge"
	_pocket_count_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pocket_count_badge.add_theme_stylebox_override("panel", _make_micro_pill_style(Color("#1A1B20"), Color("#8C6239")))
	hdr.add_child(_pocket_count_badge)

	_pocket_count_lbl = Label.new()
	_pocket_count_lbl.text = "0 ITEMS"
	_pocket_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_pocket_count_lbl, 4, MesozoicUIStyle.COL_MUTED_SAND)
	_pocket_count_badge.add_child(_pocket_count_lbl)

	var hdr_spacer := Control.new()
	hdr_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hdr_spacer)

	var qe_lbl := Label.new()
	qe_lbl.text = "[A/D] POCKETS"
	qe_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(qe_lbl, 5, MesozoicUIStyle.COL_MUTED_SAND)
	hdr.add_child(qe_lbl)

	var close_btn := _make_btn("BACK [ESC]", false)
	close_btn.name = "BagCloseButton"
	close_btn.custom_minimum_size = Vector2(54.0, 14.0)
	close_btn.pressed.connect(close_popup)
	hdr.add_child(close_btn)

	# Signature 1px pocket-colored accent runner along bottom of header strip
	_header_accent_bar = ColorRect.new()
	_header_accent_bar.name = "HeaderPocketAccentBar"
	_header_accent_bar.custom_minimum_size = Vector2(0.0, 1.0)
	_header_accent_bar.color = MesozoicUIStyle.COL_AMBER_GOLD
	hdr_wrap.add_child(_header_accent_bar)

	# 3. Top 7-Pocket Beveled 9-Slice Tab Strip (signature accent color per pocket!)
	var tab_row := HBoxContainer.new()
	tab_row.name = "BagPocketTabs"
	tab_row.add_theme_constant_override("separation", 2)
	main_vb.add_child(tab_row)
	_pocket_btns.clear()
	_pocket_btn_labels.clear()
	_pocket_btn_bars.clear()
	for i in range(POCKET_META.size()):
		var pm := POCKET_META[i]
		var p_acc := pm.get("accent", MesozoicUIStyle.COL_AMBER_GOLD) as Color
		var tab := Button.new()
		tab.name = "PocketTab_%d" % i
		tab.custom_minimum_size = Vector2(0.0, 17.0)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.focus_mode = Control.FOCUS_NONE
		tab.text = ""
		tab.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

		var thb := HBoxContainer.new()
		thb.set_anchors_preset(Control.PRESET_FULL_RECT)
		thb.offset_left = 2.0
		thb.offset_right = -2.0
		thb.offset_top = 1.0
		thb.offset_bottom = -2.0
		thb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thb.alignment = BoxContainer.ALIGNMENT_CENTER
		thb.add_theme_constant_override("separation", 2)
		tab.add_child(thb)

		var pico := TextureRect.new()
		if str(pm["icon"]) == "orbs":
			pico.texture = HD2DMenuIcons.get_item_preview_icon("poke_ball", "BALLS", p_acc)
		else:
			pico.texture = HD2DMenuIcons.get_menu_icon(str(pm["icon"]), p_acc)
		pico.custom_minimum_size = Vector2(11.0, 11.0)
		pico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thb.add_child(pico)

		var plbl := Label.new()
		plbl.text = str(pm["short"])
		plbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(plbl, 5, MesozoicUIStyle.COL_CREAM_TEXT)
		thb.add_child(plbl)
		_pocket_btn_labels.append(plbl)

		# Subtle 2px pocket accent underline bar along bottom of active tab
		var abar := ColorRect.new()
		abar.name = "PocketTabAccentLine"
		abar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		abar.color = p_acc
		abar.visible = false
		abar.anchor_left = 0.0
		abar.anchor_right = 1.0
		abar.anchor_top = 1.0
		abar.anchor_bottom = 1.0
		abar.offset_left = 3.0
		abar.offset_right = -3.0
		abar.offset_top = -2.0
		abar.offset_bottom = -0.5
		tab.add_child(abar)
		_pocket_btn_bars.append(abar)

		var pi := i
		tab.pressed.connect(func() -> void: set_pocket(pi))
		tab_row.add_child(tab)
		_pocket_btns.append(tab)

	_top_sep = ColorRect.new()
	_top_sep.custom_minimum_size = Vector2(0.0, 1.0)
	_top_sep.color = Color(0.549, 0.384, 0.224, 0.55)
	main_vb.add_child(_top_sep)

	# 4. Two-Column Body: Left Scrollable Item List + Right B2W2 Inspector Pane
	var body_hb := HBoxContainer.new()
	body_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 5)
	main_vb.add_child(body_hb)

	# LEFT COLUMN: Recessed 9-Slice Carved-Basalt Item List + Custom Dark-Basalt & Bronze Scrollbar
	var list_frame := PanelContainer.new()
	list_frame.name = "BagItemListFrame"
	list_frame.custom_minimum_size = Vector2(186.0, 0.0)
	list_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_frame.clip_contents = true
	list_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	list_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(3, 3, MesozoicUIStyle.COL_BRONZE_DIM))
	body_hb.add_child(list_frame)

	_list_scroll = ScrollContainer.new()
	_list_scroll.name = "BagItemScroll"
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.clip_contents = true
	_list_scroll.follow_focus = false
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	list_frame.add_child(_list_scroll)
	DexArt.apply_bronze_scrollbar(_list_scroll)

	var list_margin := MarginContainer.new()
	list_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_margin.add_theme_constant_override("margin_right", 2)
	_list_scroll.add_child(list_margin)

	_list_box = VBoxContainer.new()
	_list_box.name = "BagItemListVBox"
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 2)
	list_margin.add_child(_list_box)

	# RIGHT COLUMN: Tactile B2W2 Inspector Pane (Pedestal Stage + Metadata Tags + Flavor Card + Catch Telemetry / Item Details + Amber CTA)
	_detail_panel = PanelContainer.new()
	_detail_panel.name = "BagInspectorPane"
	_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, MesozoicUIStyle.COL_BRONZE_BORDER))
	body_hb.add_child(_detail_panel)

	var det_vb := VBoxContainer.new()
	det_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det_vb.add_theme_constant_override("separation", 4)
	_detail_panel.add_child(det_vb)

	# Top Inspector Row: Spotlight Pedestal Stage (44x44) + Clean Header Metadata
	var top_prev := HBoxContainer.new()
	top_prev.add_theme_constant_override("separation", 6)
	det_vb.add_child(top_prev)

	_pedestal_panel = PanelContainer.new()
	_pedestal_panel.name = "ItemPedestalStage"
	_pedestal_panel.custom_minimum_size = Vector2(44.0, 44.0)
	_pedestal_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pedestal_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pedestal_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#111218"), Color("#8C6239"), 2, 2, 2, true)
	)
	top_prev.add_child(_pedestal_panel)

	var ped_canvas := Control.new()
	ped_canvas.name = "PedestalCanvas"
	ped_canvas.custom_minimum_size = Vector2(40.0, 40.0)
	ped_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ped_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pedestal_panel.add_child(ped_canvas)

	_pedestal_backdrop = Control.new()
	_pedestal_backdrop.name = "PedestalSpotlightBackdrop"
	_pedestal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pedestal_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pedestal_backdrop.draw.connect(_draw_pedestal_spotlight.bind(_pedestal_backdrop))
	ped_canvas.add_child(_pedestal_backdrop)

	_preview_icon = TextureRect.new()
	_preview_icon.name = "InspectorItemSprite"
	_preview_icon.anchor_left = 0.0
	_preview_icon.anchor_right = 0.0
	_preview_icon.anchor_top = 0.0
	_preview_icon.anchor_bottom = 0.0
	_preview_icon.offset_left = 5.0
	_preview_icon.offset_right = 35.0
	_preview_icon.offset_top = 4.0
	_preview_icon.offset_bottom = 34.0
	_preview_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ped_canvas.add_child(_preview_icon)

	var meta_vb := VBoxContainer.new()
	meta_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_vb.add_theme_constant_override("separation", 3)
	top_prev.add_child(meta_vb)

	_preview_name_lbl = Label.new()
	_preview_name_lbl.name = "InspectorItemName"
	_preview_name_lbl.text = "—"
	_preview_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_preview_name_lbl, 7, MesozoicUIStyle.COL_CREAM_TEXT)
	meta_vb.add_child(_preview_name_lbl)

	# Useful Metadata Tag Pills (e.g., [RATE: 1.0x]  [OWNED: x6] — zero redundant "POKÉBALL" subtitle!)
	_meta_tags_row = HBoxContainer.new()
	_meta_tags_row.name = "InspectorMetaTagsRow"
	_meta_tags_row.add_theme_constant_override("separation", 3)
	meta_vb.add_child(_meta_tags_row)

	var tag1_p := PanelContainer.new()
	tag1_p.name = "InspectorRatePill"
	tag1_p.add_theme_stylebox_override("panel", _make_micro_pill_style(Color("#241914"), Color("#E8603C")))
	_meta_tags_row.add_child(tag1_p)
	_preview_cat_lbl = Label.new()
	_preview_cat_lbl.name = "InspectorRateLabel"
	_preview_cat_lbl.text = "RATE: 1.0x"
	_preview_cat_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_preview_cat_lbl, 4, Color("#FFD8B8"))
	tag1_p.add_child(_preview_cat_lbl)

	var tag2_p := PanelContainer.new()
	tag2_p.name = "InspectorOwnedPill"
	tag2_p.add_theme_stylebox_override("panel", _make_micro_pill_style(Color("#1A1B20"), Color("#8C6239")))
	_meta_tags_row.add_child(tag2_p)
	_preview_qty_lbl = Label.new()
	_preview_qty_lbl.name = "InspectorOwnedLabel"
	_preview_qty_lbl.text = "OWNED: x0"
	_preview_qty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_preview_qty_lbl, 4, MesozoicUIStyle.COL_AMBER_BRIGHT)
	tag2_p.add_child(_preview_qty_lbl)

	_preview_sub_lbl = Label.new()
	_preview_sub_lbl.name = "InspectorSubMetaLabel"
	_preview_sub_lbl.text = ""
	_preview_sub_lbl.clip_text = true
	_style_label(_preview_sub_lbl, 4, MesozoicUIStyle.COL_MUTED_SAND)
	meta_vb.add_child(_preview_sub_lbl)

	# Compact Flavor Description Card
	var desc_frame := PanelContainer.new()
	desc_frame.name = "InspectorFlavorCard"
	desc_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_frame.custom_minimum_size = Vector2(0.0, 30.0)
	desc_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	desc_frame.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#13141B"), Color("#5C462E"), 5, 3, 3, true)
	)
	det_vb.add_child(desc_frame)

	_preview_desc_lbl = Label.new()
	_preview_desc_lbl.name = "InspectorFlavorText"
	_preview_desc_lbl.text = "Select an item to view details."
	_preview_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_preview_desc_lbl, 5, MesozoicUIStyle.COL_CREAM_TEXT)
	desc_frame.add_child(_preview_desc_lbl)

	# Structured Sub-Panel: Live Catch Telemetry (battle BALLS) OR Item Details (overworld / non-Balls)
	_telemetry_panel = PanelContainer.new()
	_telemetry_panel.name = "BagTelemetryPanel"
	_telemetry_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_telemetry_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_telemetry_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_telemetry_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.make_chamfered_card_9slice(Color("#16171E"), Color("#8C6239"), 5, 3, 3, false)
	)
	det_vb.add_child(_telemetry_panel)

	_telemetry_vbox = VBoxContainer.new()
	_telemetry_vbox.name = "BagTelemetryVBox"
	_telemetry_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_telemetry_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_telemetry_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_telemetry_vbox.add_theme_constant_override("separation", 3)
	_telemetry_panel.add_child(_telemetry_vbox)

	# Prominent Beveled Amber CTA Action Row
	_action_box = VBoxContainer.new()
	_action_box.name = "BagActionBox"
	_action_box.add_theme_constant_override("separation", 3)
	det_vb.add_child(_action_box)

	# 5. Solid Opaque Carved-Basalt Footer Bar (#1A1B20 + thin aged-bronze top border — zero Battle HUD bleed-through!)
	var foot_guard := ColorRect.new()
	foot_guard.name = "FooterOpaqueGuard"
	foot_guard.color = Color("#0D0E12")
	foot_guard.anchor_left = 0.0
	foot_guard.anchor_right = 1.0
	foot_guard.anchor_top = 1.0
	foot_guard.anchor_bottom = 1.0
	foot_guard.offset_top = -22.0
	foot_guard.offset_bottom = 0.0
	foot_guard.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(foot_guard)

	_footer_bar = PanelContainer.new()
	_footer_bar.name = "BagSolidFooterBar"
	_footer_bar.anchor_left = 0.0
	_footer_bar.anchor_right = 1.0
	_footer_bar.anchor_top = 1.0
	_footer_bar.anchor_bottom = 1.0
	_footer_bar.offset_left = 0.0
	_footer_bar.offset_right = 0.0
	_footer_bar.offset_top = -20.0
	_footer_bar.offset_bottom = 0.0
	_footer_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_footer_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_footer_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 10.0, 3.0, 10.0, 2.0))
	root.add_child(_footer_bar)

	var fhb := HBoxContainer.new()
	fhb.add_theme_constant_override("separation", 6)
	_footer_bar.add_child(fhb)

	var f_hint := Label.new()
	f_hint.name = "BagFooterHintLabel"
	f_hint.text = "[W/S] Move  ·  [A/D] Pockets  ·  [E/Enter] Confirm  ·  [Esc] Back"
	f_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(f_hint, 5, Color("#D8CCB4"))
	fhb.add_child(f_hint)

	_feedback_lbl = Label.new()
	_feedback_lbl.name = "BagFooterFeedbackLabel"
	_feedback_lbl.text = ""
	_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feedback_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_feedback_lbl, 5, MesozoicUIStyle.COL_AMBER_BRIGHT)
	fhb.add_child(_feedback_lbl)

	# 6. Slide-In Left Party Target Strip (slides smoothly in over left panel when using/giving an item!)
	_party_drawer_panel = PanelContainer.new()
	_party_drawer_panel.name = "BagPartyTargetStrip"
	_party_drawer_panel.position = Vector2(-190.0, 30.0)
	_party_drawer_panel.size = Vector2(186.0, 174.0)
	_party_drawer_panel.visible = false
	_party_drawer_panel.z_index = 20
	_party_drawer_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_party_drawer_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_basalt_9slice(5, 4, true))
	root.add_child(_party_drawer_panel)

	var pd_vb := VBoxContainer.new()
	pd_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pd_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pd_vb.add_theme_constant_override("separation", 2)
	_party_drawer_panel.add_child(pd_vb)

	var pd_hdr := HBoxContainer.new()
	pd_vb.add_child(pd_hdr)
	_party_drawer_title = Label.new()
	_party_drawer_title.text = "CHOOSE TARGET PARTNER"
	_party_drawer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_party_drawer_title, 6, MesozoicUIStyle.COL_AMBER_GOLD)
	pd_hdr.add_child(_party_drawer_title)

	var pd_cancel := _make_btn("CANCEL", false)
	pd_cancel.custom_minimum_size = Vector2(40.0, 13.0)
	pd_cancel.pressed.connect(_close_party_target_drawer)
	pd_hdr.add_child(pd_cancel)

	_party_drawer_list = VBoxContainer.new()
	_party_drawer_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_drawer_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_drawer_list.add_theme_constant_override("separation", 2)
	pd_vb.add_child(_party_drawer_list)


func _draw_pedestal_spotlight(ctrl: Control) -> void:
	## Renders a subtle radial spotlight glow matching the active pocket's accent color
	## plus a carved stone pedestal disc and contact shadow directly beneath the item sprite.
	if not is_instance_valid(ctrl):
		return
	var s := ctrl.size
	if s.x < 12.0 or s.y < 12.0:
		return
	var cx := s.x * 0.5
	var cy := s.y * 0.48
	var acc := _active_accent

	# Layered pixel-art radial spotlight halo matching active pocket accent
	ctrl.draw_circle(Vector2(cx, cy), 18.0, Color(acc.r, acc.g, acc.b, 0.08))
	ctrl.draw_circle(Vector2(cx, cy), 13.5, Color(acc.r, acc.g, acc.b, 0.14))
	ctrl.draw_circle(Vector2(cx, cy), 9.0, Color(acc.r, acc.g, acc.b, 0.18))

	# Carved stone circular pedestal plinth & recessed rim at bottom of spotlight stage
	var py := s.y - 6.5
	var pts_outer := PackedVector2Array()
	var pts_inner := PackedVector2Array()
	for seg in range(20):
		var a := (float(seg) / 20.0) * TAU
		pts_outer.append(Vector2(cx + cos(a) * 14.5, py + sin(a) * 4.0))
		pts_inner.append(Vector2(cx + cos(a) * 10.5, py + sin(a) * 2.5))
	ctrl.draw_colored_polygon(pts_outer, Color("#1D1F28"))
	ctrl.draw_polyline(pts_outer + PackedVector2Array([pts_outer[0]]), Color(acc.r, acc.g, acc.b, 0.55), 1.0)
	ctrl.draw_colored_polygon(pts_inner, Color(0.03, 0.035, 0.05, 0.72))

	# Subtle corner bronze studs inside pedestal window
	for pt in [Vector2(2.0, 2.0), Vector2(s.x - 3.0, 2.0), Vector2(2.0, s.y - 3.0), Vector2(s.x - 3.0, s.y - 3.0)]:
		ctrl.draw_rect(Rect2(pt, Vector2(1.0, 1.0)), Color(acc.r, acc.g, acc.b, 0.70))


func _draw_catch_odds_bar(ctrl: Control) -> void:
	## Draws a crisp 10-segment color-coded Catch Odds Bar inside the Live Catch Telemetry panel!
	if not is_instance_valid(ctrl):
		return
	var s := ctrl.size
	if s.x < 24.0 or s.y < 4.0:
		return
	var seg_count := 10
	var gap := 2.0
	var seg_w := (s.x - gap * float(seg_count - 1)) / float(seg_count)
	var lit_exact := clampf(float(_active_catch_pct) / 10.0, 0.0, float(seg_count))
	var col := _active_catch_col
	var hi_col := col.lightened(0.32)
	var dk_col := col.darkened(0.28)

	for i in range(seg_count):
		var x0 := float(i) * (seg_w + gap)
		var r := Rect2(x0, 0.0, seg_w, s.y)
		# Recessed dark basalt socket
		ctrl.draw_rect(r, Color("#0C0D12"))
		ctrl.draw_rect(r, Color("#3B2E22"), false, 1.0)
		var fill_frac := clampf(lit_exact - float(i), 0.0, 1.0)
		if fill_frac > 0.02:
			var fw := maxf(1.0, (seg_w - 2.0) * fill_frac)
			var fr := Rect2(x0 + 1.0, 1.0, fw, s.y - 2.0)
			ctrl.draw_rect(fr, col)
			ctrl.draw_rect(Rect2(x0 + 1.0, 1.0, fw, 1.2), hi_col)
			ctrl.draw_rect(Rect2(x0 + 1.0, s.y - 2.0, fw, 1.0), dk_col)


func _refresh_all() -> void:
	selected_party_index = clampi(selected_party_index, 0, maxi(0, GameState.party.size() - 1))
	if selected_party_index < GameState.party.size() and bool(GameState.party[selected_party_index].get("is_egg", false)):
		var ready_idx := GameState.get_first_battle_ready_party_index()
		if ready_idx >= 0:
			selected_party_index = ready_idx

	var pm := POCKET_META[active_pocket]
	_active_accent = _get_pocket_accent(active_pocket)

	if is_instance_valid(_pocket_title_lbl):
		_pocket_title_lbl.text = "BAG  —  %s" % str(pm["title"])
		_pocket_title_lbl.add_theme_color_override("font_color", _active_accent.lightened(0.26))
	if is_instance_valid(_bag_icon_rect):
		_bag_icon_rect.texture = HD2DMenuIcons.get_menu_icon("bag", _active_accent.lightened(0.18))
	if is_instance_valid(_header_accent_bar):
		_header_accent_bar.color = Color(_active_accent.r, _active_accent.g, _active_accent.b, 0.85)
	if is_instance_valid(_header_strip):
		var hdr_bg := Color("#16171E").lerp(_active_accent.darkened(0.68), 0.22)
		var hdr_bd := MesozoicUIStyle.COL_BRONZE_BORDER.lerp(_active_accent, 0.45)
		_header_strip.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(hdr_bg, hdr_bd, 6, 3, 2, false))
	if is_instance_valid(_top_sep):
		_top_sep.color = Color(_active_accent.r, _active_accent.g, _active_accent.b, 0.42)
	if is_instance_valid(_pedestal_panel):
		var ped_bd := MesozoicUIStyle.COL_BRONZE_BORDER.lerp(_active_accent, 0.50)
		_pedestal_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(Color("#101117"), ped_bd, 2, 2, 2, true))
	if is_instance_valid(_pedestal_backdrop):
		_pedestal_backdrop.queue_redraw()

	# Refresh 7 Pocket Tabs with beveled 9-slice frames & per-pocket signature accent rims
	for i in range(_pocket_btns.size()):
		var is_act := (i == active_pocket)
		var tab_acc := _get_pocket_accent(i)
		var act_bg := Color("#1A1B20").lerp(tab_acc.darkened(0.55), 0.34)
		var norm_sb := MesozoicUIStyle.make_chamfered_card_9slice(
			act_bg if is_act else Color("#14151B"),
			tab_acc if is_act else MesozoicUIStyle.COL_BRONZE_DIM,
			2, 2, 2, not is_act
		)
		var hov_sb := MesozoicUIStyle.make_chamfered_card_9slice(
			Color("#1A1B20").lerp(tab_acc.darkened(0.52), 0.28),
			tab_acc.lightened(0.15),
			2, 2, 2, false
		)
		_pocket_btns[i].add_theme_stylebox_override("normal", norm_sb)
		_pocket_btns[i].add_theme_stylebox_override("hover", hov_sb)
		_pocket_btns[i].add_theme_stylebox_override("focus", hov_sb)
		if i < _pocket_btn_labels.size() and is_instance_valid(_pocket_btn_labels[i]):
			_pocket_btn_labels[i].add_theme_color_override(
				"font_color",
				tab_acc.lightened(0.38) if is_act else Color("#CFC4AC")
			)
		if i < _pocket_btn_bars.size() and is_instance_valid(_pocket_btn_bars[i]):
			_pocket_btn_bars[i].visible = is_act
			_pocket_btn_bars[i].color = tab_acc

	_current_items = _collect_items_for_pocket(active_pocket)
	if is_instance_valid(_pocket_count_lbl):
		var n_types := _current_items.size()
		_pocket_count_lbl.text = "%d %s" % [n_types, "ITEM" if n_types == 1 else "ITEMS"]
	if is_instance_valid(_pocket_count_badge):
		_pocket_count_badge.add_theme_stylebox_override(
			"panel",
			_make_micro_pill_style(Color("#121318"), _active_accent.lerp(MesozoicUIStyle.COL_BRONZE_BORDER, 0.55))
		)

	if _current_items.is_empty():
		selected_item_index = 0
	else:
		selected_item_index = clampi(selected_item_index, 0, _current_items.size() - 1)

	_rebuild_item_list()
	_refresh_selected_preview()
	if not _party_target_mode.is_empty():
		_refresh_party_target_list()


func _collect_items_for_pocket(pocket_idx: int) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	match pocket_idx:
		0: # MEDICINE (Potions, Revives, Amber-Nectar, Vitamins, EV Berries, Nature Mints, Ability items)
			for raw_id in GameState.RECOVERY_ITEMS.keys():
				var iid := str(raw_id)
				var qty := int(GameState.bag.get(iid, 0))
				if qty <= 0:
					continue
				var spec: Dictionary = GameState.RECOVERY_ITEMS[iid] as Dictionary
				var heal_n := int(spec.get("heal", spec.get("heal_hp", 0)))
				var exp_n := int(spec.get("exp_grant", 0))
				var eff_short := ""
				if bool(spec.get("level_up", false)):
					eff_short = "+1 LEVEL"
				elif exp_n > 0:
					eff_short = "+%d EXP" % exp_n
				elif bool(spec.get("revive", false)):
					eff_short = "MAX REVIVE" if float(spec.get("revive_ratio", 0.5)) >= 1.0 else "REVIVE 50%"
				elif heal_n >= 9999:
					eff_short = "MAX HP+CURE" if bool(spec.get("cure_status", false)) else "FULL HP"
				elif heal_n > 0:
					eff_short = "+%d HP" % heal_n
				elif bool(spec.get("cure_status", false)):
					eff_short = "CURE STATUS"
				elif iid == "escape_rope":
					eff_short = "EXIT CAVE"
				else:
					eff_short = "FIELD USE"
				items.append({
					"id": iid, "name": str(spec.get("display_name", iid.replace("_", " ").capitalize())),
					"qty": qty, "qty_str": "x%d" % qty, "category": "MEDICINE", "kind": "escape_rope" if iid == "escape_rope" else "recovery",
					"price": int(spec.get("price", 300)),
					"effect_short": eff_short,
					"desc": str(spec.get("desc", "Restores HP or cures status conditions.")),
					"tint": Color("#D8A85C") if iid == "escape_rope" else Color("#54C476"), "can_use": true, "can_give": false,
				})
			var nec_qty := int(GameState.bag.get("amber_nectar", 0))
			if nec_qty > 0 and not GameState.RECOVERY_ITEMS.has("amber_nectar"):
				var bspec: Dictionary = GameState.BOTANY_ITEMS.get("amber_nectar", {}) as Dictionary
				items.append({
					"id": "amber_nectar", "name": str(bspec.get("display_name", "Amber-Nectar")),
					"qty": nec_qty, "qty_str": "x%d" % nec_qty, "category": "MEDICINE", "kind": "recovery",
					"price": int(bspec.get("price", 1500)),
					"effect_short": "100% HP + CURE",
					"desc": str(bspec.get("desc", "Restores 100% HP and cures all status conditions.")),
					"tint": Color("#FFB84D"), "can_use": true, "can_give": false,
				})
			for raw_v in GameState.VITAMINS.keys():
				var vid := str(raw_v)
				var vqty := int(GameState.bag.get(vid, 0))
				if vqty <= 0:
					continue
				var vspec: Dictionary = GameState.VITAMINS[vid] as Dictionary
				items.append({
					"id": vid, "name": str(vspec.get("label", vid)), "qty": vqty, "qty_str": "x%d" % vqty,
					"category": "VITAMIN", "kind": "vitamin",
					"price": 5000,
					"effect_short": "+10 %s EV" % str(vspec.get("short", "STAT")),
					"desc": "Raises %s EVs by +10 (max 252 per stat / 510 total)." % str(vspec.get("short", "STAT")),
					"tint": Color("#62D892"), "can_use": true, "can_give": false,
				})
			for raw_eb in GameState.EV_BERRIES.keys():
				var ebid := str(raw_eb)
				var ebqty := int(GameState.bag.get(ebid, 0))
				if ebqty <= 0:
					continue
				var ebspec: Dictionary = GameState.EV_BERRIES[ebid] as Dictionary
				items.append({
					"id": ebid, "name": str(ebspec.get("label", ebid)), "qty": ebqty, "qty_str": "x%d" % ebqty,
					"category": "TRAINING", "kind": "ev_berry",
					"price": 200,
					"effect_short": "-10 %s EV" % str(ebspec.get("short", "STAT")),
					"desc": "Reduces %s EVs by -10 to re-tune competitive training." % str(ebspec.get("short", "STAT")),
					"tint": Color("#C284E8"), "can_use": true, "can_give": false,
				})
			for mint_id in GameState.get_usable_mint_item_ids():
				var mqty := int(GameState.bag.get(mint_id, 0))
				if mqty <= 0:
					continue
				var nat_id := GameState.get_mint_nature_id(mint_id)
				items.append({
					"id": mint_id, "name": mint_id.replace("_", " ").capitalize(), "qty": mqty, "qty_str": "x%d" % mqty,
					"category": "NATURE MINT", "kind": "mint",
					"price": 2500,
					"effect_short": GameState.get_nature_summary(nat_id),
					"desc": "Reshapes stat growth modifiers immediately to %s." % GameState.get_nature_summary(nat_id),
					"tint": Color("#58D2C8"), "can_use": true, "can_give": false,
				})
			var cap_qty := int(GameState.bag.get("ability_capsule", 0))
			if cap_qty > 0:
				items.append({
					"id": "ability_capsule", "name": "Ability Capsule", "qty": cap_qty, "qty_str": "x%d" % cap_qty,
					"category": "TUNING", "kind": "ability_capsule",
					"price": 5000, "effect_short": "SWAP ABILITY",
					"desc": "Swaps standard Ability (supports Head & Body parent abilities on fusions).",
					"tint": Color("#4CC4D8"), "can_use": true, "can_give": false,
				})
			var patch_qty := int(GameState.bag.get("ability_patch", 0))
			if patch_qty > 0:
				items.append({
					"id": "ability_patch", "name": "Ability Patch", "qty": patch_qty, "qty_str": "x%d" % patch_qty,
					"category": "TUNING", "kind": "ability_patch",
					"price": 10000, "effect_short": "HIDDEN ABILITY",
					"desc": "Unlocks & equips Hidden Ability (cycles Head/Body Hidden Abilities on fusions).",
					"tint": Color("#FFB84D"), "can_use": true, "can_give": false,
				})
			var bc_qty := int(GameState.bag.get("amber_bottle_cap", 0))
			if bc_qty > 0:
				items.append({
					"id": "amber_bottle_cap", "name": "Amber Bottle Cap", "qty": bc_qty, "qty_str": "x%d" % bc_qty,
					"category": "TUNING", "kind": "bottle_cap",
					"price": 6000, "effect_short": "HYPER TRAIN IV",
					"desc": "Hyper Trains a creature's lowest non-max IV to 31 immediately.",
					"tint": Color("#F4B844"), "can_use": true, "can_give": false,
				})
			var gbc_qty := int(GameState.bag.get("gold_amber_bottle_cap", 0))
			if gbc_qty > 0:
				items.append({
					"id": "gold_amber_bottle_cap", "name": "Gold Amber Bottle Cap", "qty": gbc_qty, "qty_str": "x%d" % gbc_qty,
					"category": "TUNING", "kind": "gold_bottle_cap",
					"price": 20000, "effect_short": "MAX ALL 6 IVS",
					"desc": "Hyper Trains ALL SIX IVs to 31 immediately.",
					"tint": Color("#FFE26A"), "can_use": true, "can_give": false,
				})
			for fh_id in ["repel", "super_repel", "max_repel", "scent_repel", "amber_lure", "super_amber_lure"]:
				var fh_qty := int(GameState.bag.get(fh_id, 0))
				if fh_qty <= 0:
					continue
				var fh_spec: Dictionary = GameState.FIELD_HUNTING_ITEMS.get(fh_id, {}) as Dictionary
				var fh_kind := str(fh_spec.get("kind", "repel"))
				items.append({
					"id": fh_id,
					"name": str(fh_spec.get("display_name", fh_id.replace("_", " ").capitalize())),
					"qty": fh_qty, "qty_str": "x%d" % fh_qty,
					"category": "AMBER LURE" if fh_kind == "lure" else "FIELD REPEL",
					"kind": "field_hunting",
					"price": int(fh_spec.get("price", 400)),
					"effect_short": "BOOST RARE" if fh_kind == "lure" else "WARD WILD",
					"desc": str(fh_spec.get("desc", "Active overworld field supply.")),
					"tint": Color("#FFB84D") if fh_kind == "lure" else Color("#58C4E8"),
					"can_use": true, "can_give": false,
				})

		1: # POKEBALLS
			# Show one stack per ball. Keep the actual inventory key for old saves.
			for stack in CaptureSystem.get_available_orbs():
				var oid := str(stack["orb_id"])
				var qty := int(stack["count"])
				var spec: Dictionary = GameState.CATCH_ORBS_CATALOG.get(stack["canonical_id"], {})
				var catch_pct: int = -1
				var catch_info: Dictionary = {}
				if in_battle_mode and battle_can_catch:
					if battle_catch_info_provider.is_valid():
						catch_info = battle_catch_info_provider.call(oid) as Dictionary
						catch_pct = int(catch_info.get("pct", -1))
					elif battle_catch_chance_provider.is_valid():
						catch_pct = int(battle_catch_chance_provider.call(oid))
				var rate_tag := _resolve_ball_rate_tag(oid, catch_info)
				items.append({
					"id": oid, "name": str(stack["name"]),
					"qty": qty, "qty_str": "x%d" % qty, "category": "POKEBALL", "kind": "orb",
					"price": int(spec.get("price", 200)),
					"rate_tag": rate_tag,
					"effect_short": "CATCH %s" % rate_tag,
					"catch_pct": catch_pct,
					"catch_info": catch_info,
					"desc": str(spec.get("desc", "Throw during wild battles to capture creatures.")),
					"tint": Color("#E25438"), "can_use": in_battle_mode and battle_can_catch, "can_give": false,
				})

		2: # BERRIES & SAP
			for raw_bid in GameState.BERRIES.keys():
				var bid := str(raw_bid)
				var bqty := int(GameState.bag.get(bid, 0))
				if bqty <= 0:
					continue
				var bspec: Dictionary = GameState.BERRIES[bid] as Dictionary
				var can_field := int(bspec.get("heal_flat", 0)) > 0 or float(bspec.get("heal_pct", 0.0)) > 0.0 or not (bspec.get("cures_statuses", []) as Array).is_empty()
				var h_flat := int(bspec.get("heal_flat", 0))
				var h_pct := int(round(float(bspec.get("heal_pct", 0.0)) * 100.0))
				var eff_s := ("+%d HP" % h_flat) if h_flat > 0 else (("+%d%% HP" % h_pct) if h_pct > 0 else "HELD / CURE")
				items.append({
					"id": bid, "name": str(bspec.get("display_name", bid)), "qty": bqty, "qty_str": "x%d" % bqty,
					"category": "BERRY & SAP", "kind": "berry",
					"price": int(bspec.get("price", 150)),
					"effect_short": eff_s,
					"desc": str(bspec.get("desc", "A vibrant Mesozoic berry. Can be fed or held in battle.")),
					"tint": bspec.get("berry_color", Color("#FFB84D")) as Color,
					"can_use": can_field, "can_give": true,
				})
			for bot_id in ["sweet_amber_honey", "spiced_honey_bait", "rich_volcanic_mulch"]:
				var qty := int(GameState.bag.get(bot_id, 0))
				if qty <= 0:
					continue
				var bspec: Dictionary = GameState.BOTANY_ITEMS.get(bot_id, {}) as Dictionary
				items.append({
					"id": bot_id, "name": str(bspec.get("display_name", bot_id.replace("_", " ").capitalize())),
					"qty": qty, "qty_str": "x%d" % qty, "category": "FORAGING SAP", "kind": "botany",
					"price": int(bspec.get("price", 250)),
					"effect_short": "FIELD FORAGE",
					"desc": str(bspec.get("desc", "Used at overworld Berry Soil patches or golden Amber-Honey Trees.")),
					"tint": Color("#FFB84D"), "can_use": false, "can_give": false,
				})

		3: # HELD RELICS (& Evolution Relics)
			for raw_id in GameState.HELD_RELIC_CATALOG.keys():
				var rid := str(raw_id)
				var qty := int(GameState.bag.get(rid, 0))
				if qty <= 0:
					continue
				var spec: Dictionary = GameState.HELD_RELIC_CATALOG[rid] as Dictionary
				var is_ambree_plate := AmbreeEvolutionDB.is_ambree_plate(rid)
				var can_resonate_ambree := is_ambree_plate and GameState.has_ambree_in_party()
				items.append({
					"id": rid, "name": str(spec.get("display_name", rid.replace("_", " ").capitalize())),
					"qty": qty, "qty_str": "x%d" % qty, "category": "ELEMENTAL PLATE" if is_ambree_plate else "HELD RELIC",
					"kind": "plate_relic" if is_ambree_plate else "held_relic",
					"price": int(spec.get("price", 1500)),
					"effect_short": "AMBREE EVO / ARCEUS" if is_ambree_plate else "COMBAT BUFF",
					"desc": str(spec.get("desc", "Equip on a party partner for real-time PB Ranked combat bonuses.")) + (" Also resonates with Ambree to trigger Plate evolution!" if is_ambree_plate else ""),
					"tint": Color("#FFD26A") if is_ambree_plate else Color("#FFB84D"),
					"can_use": can_resonate_ambree,
					"can_give": true,
				})
			for raw_eid in GameState.EVOLUTION_RELICS.keys():
				var eid := str(raw_eid)
				var eqty := int(GameState.bag.get(eid, 0))
				if eqty <= 0:
					continue
				var espec: Dictionary = GameState.EVOLUTION_RELICS[eid] as Dictionary
				items.append({
					"id": eid, "name": str(espec.get("display_name", eid.replace("_", " ").capitalize())),
					"qty": eqty, "qty_str": "x%d" % eqty, "category": "EVO RELIC", "kind": "evo_relic",
					"price": int(espec.get("price", 3000)),
					"effect_short": "EVOLUTION",
					"desc": str(espec.get("desc", "Triggers primal evolution on compatible Mesozoic species.")),
					"tint": Color("#FFD26A"), "can_use": true, "can_give": false,
				})

		4: # FOSSILS & TMS
			for fid in GameState.get_owned_fossil_item_ids():
				var fqty := int(GameState.bag.get(fid, 0))
				var meta: Dictionary = GameState.FOSSIL_CATALOG[fid] as Dictionary
				items.append({
					"id": fid, "name": str(meta.get("display_name", fid)), "qty": fqty, "qty_str": "x%d" % fqty,
					"category": "FOSSIL (%s)" % str(meta.get("era", "Triassic")).to_upper(), "kind": "fossil",
					"price": 0, "effect_short": "REVIVE AT LAB",
					"desc": "%s Revive at Prof. von Valencius's Paleo-Research Lab." % str(meta.get("lore_blurb", "")),
					"tint": Color("#D6B472"), "can_use": false, "can_give": false,
				})
			var warm_rock_qty := int(GameState.bag.get("slightly_warm_rock", 0))
			if warm_rock_qty > 0:
				items.append({
					"id": "slightly_warm_rock", "name": "Slightly Warm Rock", "qty": warm_rock_qty, "qty_str": "x%d" % warm_rock_qty,
					"category": "FOSSIL (???)", "kind": "fossil",
					"price": 500, "effect_short": "TAKE TO LAB",
					"desc": "Sold as a '100% genuine Apex Fossil' for 500G. It's a regular rock. Take it to the Fossil Revival Lab Tech.",
					"tint": Color("#9E8E80"), "can_use": false, "can_give": false,
				})
			for raw_tm in GameState.TM_CATALOG.keys():
				var tmid := str(raw_tm)
				if int(GameState.bag.get(tmid, 0)) <= 0:
					continue
				var tspec: Dictionary = GameState.TM_CATALOG[tmid] as Dictionary
				var move_id := str(tspec["move_id"])
				var mv := MoveDatabase.get_move(move_id)
				var mv_name := mv.display_name if mv != null else move_id.replace("_", " ").capitalize()
				var mv_desc := "%s | %s | CD %.1fs — Unlimited reusable PB Ranked move disc." % [
					mv.element_type.to_upper() if mv != null else "NORMAL",
					("PWR %d" % mv.power) if (mv != null and mv.power > 0) else "STATUS",
					mv.cooldown if mv != null else 2.0,
				]
				var mv_elem := mv.element_type if mv != null else "Normal"
				var mv_tint := MoveDatabase.TYPE_COLORS.get(mv_elem, Color("#4CC4D8")) as Color
				items.append({
					"id": tmid, "move_id": move_id,
					"name": "%s %s" % [str(tspec.get("code", "TM")), mv_name],
					"qty": 1, "qty_str": "∞", "category": "TM (%s)" % mv_elem.to_upper(), "kind": "tm",
					"price": int(tspec.get("price", 0)), "effect_short": mv_elem.to_upper(),
					"desc": mv_desc, "tint": mv_tint, "can_use": true, "can_give": false,
				})

		5: # KEY ITEMS
			# Infinite Fusion DNA Splicers & Reversers (always visible & usable right from your Bag!)
			if GameState != null and (GameState.has_infinite_splicers() or int(GameState.bag.get("infinite_resonance_splicers", 0)) > 0):
				items.append({
					"id": "infinite_resonance_splicers",
					"name": "Infinite Splicers",
					"qty": 1, "qty_str": "∞",
					"category": "FUSION GEAR", "kind": "fusion_splicer", "price": 0, "effect_short": "UNLIMITED FUSE",
					"desc": "Masterwork Infinite Resonance Splicers! Fuse, unfuse, or swap sprites for ANY two party creatures directly from your Bag!",
					"tint": Color("#62EEFF"), "can_use": true, "can_give": false, "can_register": false,
				})
			for sp_entry in [
				{ "id": "dna_splicer", "name": "DNA Splicer", "eff": "FUSE / SPLIT", "desc": "Fuses two party creatures into an Infinite Fusion hybrid (or separates a fusion) via the Fuse Crucible anywhere!", "tint": Color("#FFB84D") },
				{ "id": "amber_splicer", "name": "Amber Splicer", "eff": "FUSE / SPLIT", "desc": "Prehistoric amber DNA Splicer. Opens the Fuse Crucible from your Bag to fuse or separate creatures!", "tint": Color("#FFB84D") },
				{ "id": "prime_splicer", "name": "Super Splicer", "eff": "HIGH-LV FUSE", "desc": "Upgraded DNA Splicer! Opens the Fuse Crucible and preserves the higher parent level when fusing!", "tint": Color("#62EEFF") },
				{ "id": "helix_reverser", "name": "DNA Reverser", "eff": "SWAP HALVES", "desc": "Swaps a fused creature's Head & Body halves (reversing typing, stats, and custom fusion sprite)!", "tint": Color("#E096FF") },
				{ "id": "amber_reverser", "name": "Amber Reverser", "eff": "SWAP HALVES", "desc": "Swaps a fused creature's Head & Body halves!", "tint": Color("#E096FF") },
				{ "id": "dna_reverser", "name": "DNA Reverser", "eff": "SWAP HALVES", "desc": "Swaps a fused creature's Head & Body halves!", "tint": Color("#E096FF") },
			]:
				var sp_id := str(sp_entry["id"])
				var sp_qty := int(GameState.bag.get(sp_id, 0))
				if sp_qty > 0:
					var is_rev := sp_id.contains("reverser")
					items.append({
						"id": sp_id,
						"name": str(sp_entry["name"]),
						"qty": sp_qty, "qty_str": "x%d" % sp_qty,
						"category": "FUSION GEAR",
						"kind": "fusion_reverser" if is_rev else "fusion_splicer",
						"price": 250 if is_rev else (600 if sp_id == "prime_splicer" else 300),
						"effect_short": str(sp_entry["eff"]),
						"desc": str(sp_entry["desc"]),
						"tint": sp_entry["tint"] as Color,
						"can_use": true, "can_give": false, "can_register": false,
					})
			if GameState.has_bicycle():
				var bmeta: Dictionary = GameState.KEY_ITEMS_CATALOG.get("bicycle", {}) as Dictionary
				items.append({
					"id": "bicycle",
					"name": str(bmeta.get("display_name", "Paleo-Bike")),
					"qty": 1,
					"qty_str": "RIDING" if GameState.is_riding_bicycle else _key_reg_tag("bicycle"),
					"category": "KEY ITEM", "kind": "bicycle", "price": 0, "effect_short": "1.7x SPEED",
					"desc": str(bmeta.get("desc", "Master Cog's All-Terrain Amber-Drive Paleo-Bike (1.7x speed). Press [B] outdoors to mount/dismount and [Space] to Acro-Hop!")),
					"tint": Color("#E25438"), "can_use": true, "can_give": false, "can_register": true,
				})
			if GameState.has_amber_drive_sprocket():
				var smeta: Dictionary = GameState.KEY_ITEMS_CATALOG.get("amber_drive_sprocket", {}) as Dictionary
				items.append({
					"id": "amber_drive_sprocket",
					"name": str(smeta.get("display_name", "Amber-Drive Sprocket")),
					"qty": 1, "qty_str": "QUEST", "category": "KEY ITEM", "kind": "key_info",
					"price": 0, "effect_short": "STORY ITEM",
					"desc": str(smeta.get("desc", "Master Cog's precision amber-alloy drive gear recovered from Preservation Society grunts on Route 1.")),
					"tint": Color("#FFB84D"), "can_use": false, "can_give": false, "can_register": false,
				})
			if GameState != null and bool(GameState.get_flag("has_running_shoes", false)):
				var ar_on := TrainerSettings != null and TrainerSettings.auto_run_enabled
				items.append({
					"id": "running_shoes", "name": "Running Shoes", "qty": 1, "qty_str": _key_reg_tag("running_shoes"),
					"category": "KEY ITEM", "kind": "running_shoes", "price": 0,
					"effect_short": "AUTO-RUN ON" if ar_on else "AUTO-RUN OFF",
					"desc": "High-traction expedition shoes from Mom. Hold [SHIFT] to sprint, or press [CAPSLOCK] / toggle here for HGSS-style Auto-Run!",
					"tint": Color("#E85848"), "can_use": true, "can_give": false, "can_register": true,
				})
			if ChallengerBeacon.has_beacon():
				items.append({
					"id": "challenger_beacon", "name": "Challenger Beacon", "qty": 1, "qty_str": _key_reg_tag("challenger_beacon"),
					"category": "KEY ITEM", "kind": "challenger_beacon", "price": 0, "effect_short": "VS REMATCH",
					"desc": "Amber Epoch's VS Seeker! Activate outdoors on routes to ping defeated trainers for scaled rematches.",
					"tint": Color("#54D4F4"), "can_use": true, "can_give": false, "can_register": true,
				})
			if MountSystem.has_mount_whistle():
				items.append({
					"id": "mount_whistle", "name": "Mount Whistle", "qty": 1, "qty_str": _key_reg_tag("mount_whistle"),
					"category": "KEY ITEM", "kind": "mount_whistle", "price": 0, "effect_short": "CALL MOUNT",
					"desc": "Carved prehistoric bone whistle that summons your unlocked Prehistoric Mount outdoors!",
					"tint": Color("#FFE088"), "can_use": true, "can_give": false, "can_register": true,
				})
			for rid: String in ["super_paleo_rod", "good_paleo_rod", "old_paleo_rod"]:
				if GameState.has_fishing_rod(rid):
					var rmeta: Dictionary = GameState.FISHING_RODS[rid] as Dictionary
					items.append({
						"id": rid, "name": str(rmeta.get("display_name", rid)), "qty": 1, "qty_str": _key_reg_tag(rid),
						"category": "KEY ITEM", "kind": "rod", "price": 0, "effect_short": "ANGLING",
						"desc": str(rmeta.get("desc", "Cast along shorelines or piers to reel in aquatic species.")),
						"tint": Color("#4CC4D8"), "can_use": true, "can_give": false, "can_register": true,
					})
			if GameState.has_bone_flute():
				var fmeta: Dictionary = GameState.KEY_ITEMS_CATALOG.get("bone_flute", {}) as Dictionary
				items.append({
					"id": "bone_flute", "name": str(fmeta.get("display_name", "Bone Flute")), "qty": 1, "qty_str": _key_reg_tag("bone_flute"),
					"category": "KEY ITEM", "kind": "bone_flute", "price": 0, "effect_short": "MELODY",
					"desc": str(fmeta.get("desc", "A carved prehistoric bone flute whose melody awakens slumbering wild dinosaurs outdoors.")),
					"tint": Color("#F4D498"), "can_use": true, "can_give": false, "can_register": true,
				})
			if GameState.has_cosmic_meteorite():
				var cm_meta: Dictionary = GameState.KEY_ITEMS_CATALOG.get("cosmic_meteorite", {}) as Dictionary
				items.append({
					"id": "cosmic_meteorite",
					"name": str(cm_meta.get("display_name", "Cosmic Meteorite")),
					"qty": 1,
					"qty_str": _key_reg_tag("cosmic_meteorite"),
					"category": "KEY ITEM",
					"kind": "cosmic_meteorite",
					"price": 0,
					"effect_short": "FORME SWAP",
					"desc": str(cm_meta.get("desc", "A warm extraterrestrial stone humming with psychic DNA resonance. Use anywhere outdoors to shift Deoxys between Normal, Attack, Defense, and Speed Formes.")),
					"tint": Color("#F862F0"),
					"can_use": true,
					"can_give": false,
					"can_register": true,
				})
			# Legendary Form-Toggle Key Items (Gracidea, Prison Bottle, Reveal Glass, Zygarde Cube)
			for tk_id: String in ["gracidea", "prison_bottle", "reveal_glass", "zygarde_cube"]:
				var tk_meta: Dictionary = GameState.KEY_ITEMS_CATALOG.get(tk_id, {}) as Dictionary
				var tk_flag := str(tk_meta.get("flag", "has_%s" % tk_id))
				if int(GameState.bag.get(tk_id, 0)) > 0 or bool(GameState.get_flag(tk_flag, false)):
					items.append({
						"id": tk_id,
						"name": str(tk_meta.get("display_name", tk_id.capitalize())),
						"qty": 1,
						"qty_str": _key_reg_tag(tk_id),
						"category": "KEY ITEM",
						"kind": "legendary_toggle",
						"price": 0,
						"effect_short": "FORM TOGGLE",
						"desc": str(tk_meta.get("desc", "Shifts compatible Legendary/Mythical partner between alternate formes.")),
						"tint": Color("#62ECFF"),
						"can_use": true,
						"can_give": false,
						"can_register": true,
					})
			# Legendary Fusion / Separation Key Items (DNA Splicers, N-Solarizer, N-Lunarizer, Reins of Unity, Tri-Core Splicer)
			for fk_id: String in ["dna_splicers", "n_solarizer", "n_lunarizer", "reins_of_unity", "tricore_splicer"]:
				var fk_meta: Dictionary = GameState.KEY_ITEMS_CATALOG.get(fk_id, {}) as Dictionary
				var fk_flag := str(fk_meta.get("flag", "has_%s" % fk_id))
				if int(GameState.bag.get(fk_id, 0)) > 0 or bool(GameState.get_flag(fk_flag, false)):
					items.append({
						"id": fk_id,
						"name": str(fk_meta.get("display_name", fk_id.replace("_", " ").capitalize())),
						"qty": 1,
						"qty_str": _key_reg_tag(fk_id),
						"category": "KEY ITEM",
						"kind": "legendary_fusion",
						"price": 0,
						"effect_short": "FUSE / SPLIT",
						"desc": str(fk_meta.get("desc", "Fuses or separates compatible Legendary partners.")),
						"tint": Color("#FFB84D"),
						"can_use": true,
						"can_give": false,
						"can_register": true,
					})
			if GameState.has_amber_gourd_pail():
				var is_port := GameState.has_portable_amber_pail()
				items.append({
					"id": "amber_gourd_pail",
					"name": "Portable Amber-Pail" if is_port else "Amber-Gourd Pail",
					"qty": 1, "qty_str": _key_reg_tag("amber_gourd_pail"),
					"category": "KEY ITEM", "kind": "key_info", "price": 0, "effect_short": "2x BERRIES",
					"desc": "Waters ALL planted Berry Soil patches simultaneously for double growth & bonus yields!" if is_port else "Waters planted Berry Soil patches to double growth speed and boost yields (+1–2 berries).",
					"tint": Color("#4CC4D8"), "can_use": false, "can_give": false, "can_register": true,
				})
			for gid in ["sonic_breaker", "thermal_skimmer", "conduit_grapple"]:
				if GameState.has_field_gear(gid):
					var gmeta := GameState.get_field_gear_data(gid)
					items.append({
						"id": gid, "name": str(gmeta.get("display_name", gid)), "qty": 1, "qty_str": _key_reg_tag(gid),
						"category": "RIG GEAR", "kind": "key_info", "price": 0, "effect_short": "TRAVERSAL",
						"desc": str(gmeta.get("usage_tip", "Field Traversal Rig module.")),
						"tint": Color("#FFB84D"), "can_use": false, "can_give": false, "can_register": true,
					})
			if GameState.has_relic_finder_charm():
				items.append({
					"id": "relic_finder_charm", "name": "Relic Finder Charm", "qty": 1, "qty_str": "ACTIVE",
					"category": "GUILD CHARM", "kind": "key_info", "price": 0, "effect_short": "+25% DROPS",
					"desc": "Passively boosts wild held-item & rare tree drop odds by +25%.",
					"tint": Color("#FFB84D"), "can_use": false, "can_give": false, "can_register": false,
				})
			if GameState.has_prismatic_amber_charm() or GameState.has_shiny_charm():
				items.append({
					"id": "prismatic_amber_charm",
					"name": "Prismatic Amber Charm" if GameState.has_prismatic_amber_charm() else "Shiny Charm",
					"qty": 1, "qty_str": "ACTIVE", "category": "CHARM", "kind": "key_info",
					"price": 0, "effect_short": "SHINY BOOST",
					"desc": "Dramatically increases shiny creature encounter odds across all habitats & raids.",
					"tint": Color("#FFD878"), "can_use": false, "can_give": false, "can_register": false,
				})
			if int(GameState.bag.get("starlight_tablet", 0)) > 0:
				items.append({
					"id": "starlight_tablet", "name": "Starlight Tablet", "qty": 1, "qty_str": "KEY",
					"category": "KEY RELIC", "kind": "key_info", "price": 0, "effect_short": "SANCTUARY",
					"desc": "Ancient celestial prism that unseals the Astral Rift Sanctuary.",
					"tint": Color("#FFD878"), "can_use": false, "can_give": false, "can_register": false,
				})
			items.append({
				"id": "apex_emblem_case", "name": "Apex Emblem Case", "qty": 1,
				"qty_str": "%d/%d" % [GameState.cleared_apex_trials.size(), GameState.APEX_TRIALS.size()],
				"category": "KEY CASE", "kind": "key_info", "price": 0,
				"effect_short": "CAP Lv.%d" % GameState.get_current_level_cap(),
				"desc": "Current Level Cap: Lv.%d. Houses earned Warden Trial Emblems." % GameState.get_current_level_cap(),
				"tint": Color("#E2B45A"), "can_use": false, "can_give": false, "can_register": false,
			})
			items.append({
				"id": "arcade_token_case", "name": "Amber Token Case", "qty": 1,
				"qty_str": "%dT" % GameState.game_tokens, "category": "KEY CASE", "kind": "key_info",
				"price": 0, "effect_short": "%d ORE" % GameState.expedition_ore,
				"desc": "Stores Amber Arcade Tokens (Amber Flip Lv.%d) & Deep-Core Ore (%d)." % [GameState.amber_flip_level, GameState.expedition_ore],
				"tint": Color("#E2B45A"), "can_use": false, "can_give": false, "can_register": false,
			})

		6: # TREASURES (Fossilized Sap Chunks & Sellables)
			var sap_qty := int(GameState.bag.get("fossilized_sap_chunk", 0))
			if sap_qty > 0:
				var s_spec: Dictionary = GameState.BOTANY_ITEMS.get("fossilized_sap_chunk", {}) as Dictionary
				items.append({
					"id": "fossilized_sap_chunk", "name": str(s_spec.get("display_name", "Fossilized Sap Chunk")),
					"qty": sap_qty, "qty_str": "x%d" % sap_qty, "category": "TREASURE", "kind": "treasure",
					"price": int(s_spec.get("price", 2500)), "effect_short": "HIGH VALUE",
					"desc": str(s_spec.get("desc", "Sells for high Pokédollars, or trade 2x at the 2F Relic Appraiser for specialized Held Relics!")),
					"tint": Color("#FFB84D"), "can_use": false, "can_give": false,
				})
			for raw_k in GameState.bag.keys():
				var kid := str(raw_k).strip_edges().to_lower()
				var kqty := int(GameState.bag.get(raw_k, 0))
				if kqty <= 0 or kid == "fossilized_sap_chunk":
					continue
				if (kid == "amber_mosquito" or kid.contains("scale") or kid.contains("nugget") or kid.contains("pearl") or kid.contains("shard")) and not GameState.HELD_RELIC_CATALOG.has(kid):
					var t_price := 2400 if kid == "amber_mosquito" else GameState.get_item_sell_price(kid)
					var t_desc := "A prehistoric mosquito preserved in radiant golden amber. Sells for ₽2,400 at any Tech-Mart." if kid == "amber_mosquito" else "A rare Mesozoic curiosity prized by Tech-Mart buyers and collectors."
					items.append({
						"id": kid, "name": kid.replace("_", " ").capitalize(), "qty": kqty, "qty_str": "x%d" % kqty,
						"category": "TREASURE", "kind": "treasure", "price": maxi(1500, t_price), "effect_short": "SELLABLE",
						"desc": t_desc,
						"tint": Color("#E8C468"), "can_use": false, "can_give": false,
					})
	return items


func _resolve_ball_rate_tag(ball_id: String, catch_info: Dictionary) -> String:
	var cid := PokeBallDatabase.normalize_ball_id(ball_id)
	if cid == "master_ball":
		return "100%"
	if not catch_info.is_empty():
		var mult := float(catch_info.get("orb_mult", 1.0))
		if mult >= 100.0:
			return "100%"
		return "%.1fx" % mult
	match cid:
		"great_ball": return "1.5x"
		"ultra_ball": return "2.0x"
		"quick_ball": return "5.0x T1"
		"dusk_ball": return "3.0x DARK"
		"timer_ball": return "1–4x"
		"net_ball", "dive_ball": return "3.5x"
		"heavy_ball", "fast_ball", "level_ball", "lure_ball", "moon_ball", "love_ball": return "4.0x"
		"dream_ball": return "4.0x SLP"
		"beast_ball": return "5.0x ANOM"
		_: return "1.0x"


func _key_reg_tag(item_id: String) -> String:
	if GameState != null and GameState.registered_key_item == item_id.strip_edges().to_lower():
		return "★REG"
	return "KEY"


func _rebuild_item_list() -> void:
	if not is_instance_valid(_list_box):
		return
	for ch in _list_box.get_children():
		_list_box.remove_child(ch)
		ch.queue_free()
	_item_buttons.clear()
	_item_arrows.clear()
	_item_bars.clear()
	_item_names.clear()
	_item_qty_panels.clear()
	_item_qty_labels.clear()

	if _current_items.is_empty():
		var empty_pad := MarginContainer.new()
		empty_pad.add_theme_constant_override("margin_left", 6)
		empty_pad.add_theme_constant_override("margin_top", 6)
		empty_pad.add_theme_constant_override("margin_right", 6)
		var empty := Label.new()
		empty.text = "This pocket is empty."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(empty, 6, MesozoicUIStyle.COL_MUTED_SAND)
		empty_pad.add_child(empty)
		_list_box.add_child(empty_pad)
		return

	var btn_controls: Array[Control] = []
	for i in range(_current_items.size()):
		var entry := _current_items[i]
		var is_sel := (i == selected_item_index)
		var btn := Button.new()
		btn.name = "BagItemRow_%d" % i
		btn.custom_minimum_size = Vector2(0.0, 18.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_contents = true
		btn.text = ""
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_apply_row_style(btn, is_sel)

		# Crisp 2px warm amber highlight bar along the left edge of the selected row
		var hbar := ColorRect.new()
		hbar.name = "RowHighlightBar"
		hbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbar.color = MesozoicUIStyle.COL_AMBER_GOLD
		hbar.visible = is_sel
		hbar.anchor_left = 0.0
		hbar.anchor_right = 0.0
		hbar.anchor_top = 0.0
		hbar.anchor_bottom = 1.0
		hbar.offset_left = 2.0
		hbar.offset_right = 4.0
		hbar.offset_top = 2.0
		hbar.offset_bottom = -2.0
		btn.add_child(hbar)
		_item_bars.append(hbar)

		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 5.0
		hb.offset_right = -4.0
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 3)
		btn.add_child(hb)

		var ptr_slot := Control.new()
		ptr_slot.custom_minimum_size = Vector2(7.0, 10.0)
		ptr_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ptr_slot.clip_contents = true
		ptr_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ptr_slot)

		var ptr := Label.new()
		ptr.name = "RowCursorArrow"
		ptr.text = "▶" if is_sel else ""
		ptr.set_anchors_preset(Control.PRESET_FULL_RECT)
		ptr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ptr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(ptr, 5, MesozoicUIStyle.COL_AMBER_BRIGHT)
		ptr_slot.add_child(ptr)
		_item_arrows.append(ptr)

		var ico := TextureRect.new()
		ico.texture = HD2DMenuIcons.get_item_preview_icon(str(entry["id"]), str(entry["category"]), entry.get("tint", MesozoicUIStyle.COL_AMBER_GOLD) as Color)
		ico.custom_minimum_size = Vector2(14.0, 14.0)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ico)

		var nm := Label.new()
		nm.text = str(entry["name"])
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(nm, 5, MesozoicUIStyle.COL_CREAM_TEXT if is_sel else Color("#D5CBB6"))
		hb.add_child(nm)
		_item_names.append(nm)

		var c_pct: int = int(entry.get("catch_pct", -1))
		if c_pct >= 0:
			var cl := Label.new()
			cl.text = "%d%%" % c_pct
			cl.custom_minimum_size = Vector2(21.0, 0.0)
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_label(cl, 5, CaptureSystem.get_catch_chance_color(c_pct))
			hb.add_child(cl)

		var qty_pill := PanelContainer.new()
		qty_pill.name = "RowQtyBadge"
		qty_pill.custom_minimum_size = Vector2(18.0, 11.0)
		qty_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		qty_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qty_pill.add_theme_stylebox_override("panel", _pill_sb_sel if is_sel else _pill_sb_norm)
		hb.add_child(qty_pill)
		_item_qty_panels.append(qty_pill)

		var ql := Label.new()
		ql.text = str(entry.get("qty_str", ""))
		ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ql.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ql.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(ql, 4, MesozoicUIStyle.COL_AMBER_BRIGHT if is_sel else MesozoicUIStyle.COL_MUTED_SAND)
		qty_pill.add_child(ql)
		_item_qty_labels.append(ql)

		var row_i := i
		btn.pressed.connect(func() -> void:
			if not _updating_selection:
				select_item(row_i)
		)
		btn.focus_entered.connect(func() -> void:
			if not _updating_selection and selected_item_index != row_i:
				select_item(row_i)
		)
		_list_box.add_child(btn)
		_item_buttons.append(btn)
		btn_controls.append(btn)

	UIFocusHelper.ensure_focus_mode_all(btn_controls)
	UIFocusHelper.wire_vertical_list(btn_controls, true)
	if selected_item_index >= 0 and selected_item_index < _item_buttons.size():
		_updating_selection = true
		_item_buttons[selected_item_index].grab_focus()
		_updating_selection = false
		call_deferred("_ensure_selected_row_visible")


func _apply_row_style(btn: Button, is_sel: bool) -> void:
	_ensure_cached_row_styles()
	btn.add_theme_stylebox_override("normal", _row_sb_sel if is_sel else _row_sb_norm)
	btn.add_theme_stylebox_override("hover", _row_sb_hover)
	btn.add_theme_stylebox_override("focus", _row_sb_sel)


func _update_item_selection_visuals() -> void:
	_ensure_cached_row_styles()
	for idx in range(_item_buttons.size()):
		var sel := (idx == selected_item_index)
		if is_instance_valid(_item_buttons[idx]):
			_apply_row_style(_item_buttons[idx], sel)
		if idx < _item_bars.size() and is_instance_valid(_item_bars[idx]):
			_item_bars[idx].visible = sel
		if idx < _item_arrows.size() and is_instance_valid(_item_arrows[idx]):
			_item_arrows[idx].text = "▶" if sel else ""
			_item_arrows[idx].position.x = float(_last_arrow_bob_px) if sel else 0.0
		if idx < _item_names.size() and is_instance_valid(_item_names[idx]):
			_item_names[idx].add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT if sel else Color("#D5CBB6"))
		if idx < _item_qty_panels.size() and is_instance_valid(_item_qty_panels[idx]):
			_item_qty_panels[idx].add_theme_stylebox_override("panel", _pill_sb_sel if sel else _pill_sb_norm)
		if idx < _item_qty_labels.size() and is_instance_valid(_item_qty_labels[idx]):
			_item_qty_labels[idx].add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if sel else MesozoicUIStyle.COL_MUTED_SAND)


func _refresh_selected_preview() -> void:
	_primary_action_btn = null
	if not is_instance_valid(_action_box):
		return
	for ch in _action_box.get_children():
		_action_box.remove_child(ch)
		ch.queue_free()

	if _current_items.is_empty() or selected_item_index < 0 or selected_item_index >= _current_items.size():
		var pm := POCKET_META[active_pocket]
		const POCKET_EMPTY_SPRITE_IDS: Array[String] = [
			"potion", "poke_ball", "amber_sitrus_berry", "amber_relic",
			"ammonite_coil_fossil", "apex_resonance_key", "fossilized_sap_chunk",
		]
		var emp_id: String = POCKET_EMPTY_SPRITE_IDS[active_pocket] if active_pocket < POCKET_EMPTY_SPRITE_IDS.size() else "amber_relic"
		_preview_icon.texture = HD2DMenuIcons.get_item_preview_icon(emp_id, str(pm["title"]), _active_accent)
		_preview_name_lbl.text = "EMPTY POCKET"
		_preview_cat_lbl.text = str(pm["short"])
		_preview_qty_lbl.text = "OWNED: 0"
		_preview_sub_lbl.text = "Visit a Tech-Mart or Forage"
		_preview_desc_lbl.text = "No items currently stored in %s." % str(pm["title"]).capitalize()
		_rebuild_item_details_panel({}, [])
		return

	var item := _current_items[selected_item_index]
	var iid_sel := str(item["id"])
	var kind := str(item.get("kind", ""))
	_preview_icon.texture = HD2DMenuIcons.get_item_preview_icon(
		iid_sel, str(item["category"]), item.get("tint", _active_accent) as Color
	)
	_preview_name_lbl.text = str(item["name"]).to_upper()

	# Clean Header Metadata Pills (RATE: 1.0x + OWNED: x6 for Pokéballs; Effect/Category + OWNED for other items)
	var rate_pill := _preview_cat_lbl.get_parent() as PanelContainer
	if is_instance_valid(rate_pill):
		rate_pill.add_theme_stylebox_override(
			"panel",
			_make_micro_pill_style(Color("#1A1B20").lerp(_active_accent.darkened(0.60), 0.35), _active_accent)
		)
	if kind == "orb":
		var rate_s := str(item.get("rate_tag", "1.0x"))
		_preview_cat_lbl.text = "RATE: %s" % rate_s
	else:
		_preview_cat_lbl.text = str(item.get("effect_short", item.get("category", "ITEM"))).left(14)
	_preview_cat_lbl.add_theme_color_override("font_color", _active_accent.lightened(0.42))
	_preview_qty_lbl.text = "OWNED: %s" % str(item.get("qty_str", "x1"))

	var holders: Array[String] = []
	var holder_party_idx: int = -1
	if kind == "held_relic":
		for pi in range(GameState.party.size()):
			var pmon: Dictionary = GameState.party[pi]
			if str(pmon.get("held_item", "")).strip_edges().to_lower() == iid_sel.to_lower():
				holders.append(str(pmon.get("display_name", "Partner")).to_upper())
				if holder_party_idx < 0:
					holder_party_idx = pi

	var sel_catch_pct: int = int(item.get("catch_pct", -1))
	if kind == "orb" and in_battle_mode and battle_can_catch and not battle_target_info.is_empty():
		var t_nm := str(battle_target_info.get("name", "WILD")).replace("Wild ", "").to_upper()
		var t_lv := int(battle_target_info.get("level", 1))
		_preview_sub_lbl.text = "TARGET: %s Lv.%d" % [t_nm, t_lv]
	elif not holders.is_empty():
		_preview_sub_lbl.text = "EQUIPPED: %s" % ", ".join(holders)
	else:
		var pr := int(item.get("price", 0))
		_preview_sub_lbl.text = ("VALUE: %s  ·  %s" % [GameState.format_pokedollars(pr), str(item.get("category", ""))]) if pr > 0 else ("CATEGORY: %s" % str(item.get("category", "")))

	# Compact flavor description card (no duplicated CATCH: % text)
	_preview_desc_lbl.text = str(item.get("desc", ""))

	# Structured Telemetry / Item Details Sub-Panel directly below flavor card
	if kind == "orb" and in_battle_mode and battle_can_catch and sel_catch_pct >= 0:
		_rebuild_catch_telemetry_panel(item, sel_catch_pct)
	else:
		_rebuild_item_details_panel(item, holders)

	# Bottom Prominent Beveled Amber CTA Button with [E] Keybind Badge
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 4)
	_action_box.add_child(row1)

	var allow_use: bool = bool(item.get("can_use", false))
	var med_blocked_reason := ""
	var is_exp_candy_or_rc := false
	if kind == "recovery":
		var rec_sp: Dictionary = GameState.RECOVERY_ITEMS.get(str(item.get("id", "")).strip_edges().to_lower(), {}) as Dictionary
		is_exp_candy_or_rc = bool(rec_sp.get("level_up", false)) or int(rec_sp.get("exp_grant", 0)) > 0
	if in_battle_mode and (is_exp_candy_or_rc or kind in ["bicycle", "rod", "escape_rope", "running_shoes", "challenger_beacon", "mount_whistle", "field_hunting", "tm", "evo_relic", "plate_relic", "cosmic_meteorite", "legendary_toggle", "legendary_fusion", "fusion_splicer", "fusion_reverser", "vitamin", "ev_berry", "mint", "ability_capsule", "ability_patch", "bottle_cap", "gold_bottle_cap"]):
		allow_use = false
	if in_battle_mode and kind in ["recovery", "berry"]:
		if not battle_medicine_allowed:
			med_blocked_reason = battle_medicine_block_reason if not battle_medicine_block_reason.is_empty() else "LOCKED IN COMPETITIVE BATTLE"
		elif battle_medicine_uses_left == 0:
			med_blocked_reason = "MED CAP REACHED (0/%d)" % maxi(1, battle_medicine_cap)
		elif battle_medicine_cooldown_left > 0.05:
			med_blocked_reason = "MED COOLDOWN (%.1fs)" % battle_medicine_cooldown_left
	if allow_use:
		var use_lbl := (
			("THROW BALL (%d%%)" % sel_catch_pct if sel_catch_pct >= 0 else "THROW BALL")
			if kind == "orb" else
			(("DISMOUNT" if GameState.is_riding_bicycle else "RIDE BIKE") if kind == "bicycle" else ("CAST ROD" if kind == "rod" else ("USE ROPE" if kind == "escape_rope" else (("AUTO-RUN: OFF" if (TrainerSettings != null and TrainerSettings.auto_run_enabled) else "AUTO-RUN: ON") if kind == "running_shoes" else ("ACTIVATE" if kind == "challenger_beacon" else ("CALL MOUNT" if kind == "mount_whistle" else ("RESONATE" if kind == "cosmic_meteorite" else ("TRANSFORM" if kind == "legendary_toggle" else ("FUSE / SPLIT" if kind == "legendary_fusion" else ("OPEN SPLICER" if kind == "fusion_splicer" else ("REVERSE FUSION" if kind == "fusion_reverser" else ("TEACH TM" if kind == "tm" else ("EVOLVE AMBREE" if kind == "plate_relic" else ("EVOLVE" if kind == "evo_relic" else "USE ITEM"))))))))))))))
		)
		if in_battle_mode and kind in ["recovery", "berry"]:
			if not med_blocked_reason.is_empty():
				use_lbl = med_blocked_reason
			elif battle_medicine_uses_left >= 0:
				use_lbl = "USE ITEM (%d/%d)" % [battle_medicine_uses_left, maxi(1, battle_medicine_cap)]
		var use_b := _make_primary_cta_btn(use_lbl, "E")
		use_b.name = "BagPrimaryCTAButton"
		use_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not med_blocked_reason.is_empty():
			use_b.disabled = true
			_feedback_lbl.text = med_blocked_reason
		use_b.pressed.connect(func() -> void:
			if kind == "orb":
				var throw_id := str(item["id"])
				close_popup()
				ball_throw_requested.emit(throw_id)
			elif kind == "bicycle":
				var bres := _try_toggle_bicycle_from_bag()
				if bool(bres.get("ok", false)):
					item_used.emit("bicycle", -1)
					close_popup()
				else:
					_feedback_lbl.text = str(bres.get("message", "Can't ride the Bicycle here!"))
			elif kind == "rod":
				if GagEncounterManager != null:
					var g_rod := GagEncounterManager.check_indoor_item_guard(str(item["id"]), null, true)
					if bool(g_rod.get("blocked", false)):
						_feedback_lbl.text = str(g_rod.get("message", "Not inside here!"))
						return
				var launched := _try_cast_rod_from_bag(str(item["id"]))
				if launched:
					item_used.emit(str(item["id"]), selected_party_index)
					close_popup()
				else:
					_feedback_lbl.text = "Face water or a pier edge to cast!"
			elif kind == "bone_flute":
				if GagEncounterManager != null:
					var g_flute := GagEncounterManager.check_indoor_item_guard("bone_flute", null, true)
					if bool(g_flute.get("blocked", false)):
						_feedback_lbl.text = str(g_flute.get("message", "Not inside here!"))
						return
				var p_raw := get_tree().get_first_node_in_group("player") if get_tree() != null else null
				if p_raw is OverworldPlayer and is_instance_valid(p_raw):
					var fres := (p_raw as OverworldPlayer).use_bone_flute()
					_feedback_lbl.text = str(fres.get("message", "Played the Bone Flute!"))
					if bool(fres.get("ok", false)):
						item_used.emit("bone_flute", -1)
				else:
					_feedback_lbl.text = "A gentle melody echoed from the Bone Flute! ✦"
			elif kind == "cosmic_meteorite":
				var mres := use_cosmic_meteorite_from_bag()
				if bool(mres.get("ok", false)):
					item_used.emit("cosmic_meteorite", int(mres.get("party_index", -1)))
				else:
					_feedback_lbl.text = str(mres.get("message", "Bring Deoxys in your party to resonate with the Cosmic Meteorite!"))
			elif kind == "legendary_toggle":
				var tres := use_legendary_toggle_from_bag(str(item["id"]))
				if bool(tres.get("ok", false)):
					item_used.emit(str(item["id"]), int(tres.get("party_index", -1)))
					_feedback_lbl.text = str(tres.get("message", "Forme transformed!"))
					_refresh_all()
				else:
					_feedback_lbl.text = str(tres.get("message", "No compatible Legendary/Mythical in party."))
			elif kind == "legendary_fusion":
				var fres := use_legendary_fusion_from_bag(str(item["id"]))
				if bool(fres.get("ok", false)):
					item_used.emit(str(item["id"]), -1)
				else:
					_feedback_lbl.text = str(fres.get("message", "Place the compatible Legendary pair in your party."))
			elif kind == "fusion_splicer":
				var sres := use_fusion_splicer_from_bag(str(item["id"]))
				if bool(sres.get("ok", false)):
					item_used.emit(str(item["id"]), -1)
				else:
					_feedback_lbl.text = str(sres.get("message", "Need 2 unfused party creatures to splice!"))
			elif kind == "fusion_reverser":
				var has_fused := false
				for pm in GameState.party:
					if pm is Dictionary and bool((pm as Dictionary).get("is_fused", false)) and not bool((pm as Dictionary).get("is_triple_fused", false)):
						has_fused = true
						break
				if not has_fused:
					_feedback_lbl.text = "No fused creature in your party to reverse!"
				else:
					_open_party_target_drawer("use", item)
			elif kind == "running_shoes":
				if TrainerSettings != null:
					var now_ar := TrainerSettings.toggle_auto_run(true)
					if AudioManager != null:
						AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
					_feedback_lbl.text = "Running Shoes Auto-Run: %s!" % ("ON" if now_ar else "OFF")
					item_used.emit("running_shoes", -1)
					_refresh_all()
			elif kind == "challenger_beacon":
				var p_cb := get_tree().get_first_node_in_group("player") if get_tree() != null else null
				if p_cb is OverworldPlayer and is_instance_valid(p_cb) and not (p_cb as OverworldPlayer).is_in_indoor_scene():
					if not ChallengerBeacon.is_charged():
						if AudioManager != null:
							AudioManager.play_ui_sfx("cancel")
						var steps_left := ChallengerBeacon.CHARGE_STEPS_REQUIRED - ChallengerBeacon.get_charge_steps()
						_feedback_lbl.text = "Needs %d more steps to charge (%d/%d)!" % [steps_left, ChallengerBeacon.get_charge_steps(), ChallengerBeacon.CHARGE_STEPS_REQUIRED]
						return
					var bz_cb := (p_cb as OverworldPlayer)._find_parent_overworld_zone()
					if bz_cb == null:
						_feedback_lbl.text = "Step outdoors onto a route to ping trainers!"
						return
					var par_cb := get_parent()
					while par_cb != null:
						if par_cb.has_method("close_menu"):
							par_cb.call("close_menu")
							break
						par_cb = par_cb.get_parent()
					close_popup()
					ChallengerBeacon.activate_in_zone(bz_cb, p_cb as OverworldPlayer)
				else:
					_feedback_lbl.text = "Step outdoors onto a route to ping trainers!"
			elif kind == "mount_whistle":
				var p_mw := get_tree().get_first_node_in_group("player") if get_tree() != null else null
				if p_mw is OverworldPlayer and is_instance_valid(p_mw) and not (p_mw as OverworldPlayer).is_in_indoor_scene():
					if MountSystem.get_unlocked_mounts().is_empty():
						if AudioManager != null:
							AudioManager.play_ui_sfx("cancel")
						_feedback_lbl.text = "Clear Warden Trials to unlock Prehistoric Mounts first!"
						return
					var par_mw := get_parent()
					while par_mw != null:
						if par_mw.has_method("close_menu"):
							par_mw.call("close_menu")
							break
						par_mw = par_mw.get_parent()
					close_popup()
					var m_res := MountSystem.cycle_mount(p_mw as OverworldPlayer, false)
					if bool(m_res.get("ok", false)) and is_instance_valid(p_mw):
						var m_nm := str(m_res.get("display_name", ""))
						(p_mw as OverworldPlayer)._show_indoor_bike_toast(("Summoned %s!" % m_nm) if not m_nm.is_empty() else "Dismounted Prehistoric Mount.")
				else:
					_feedback_lbl.text = "Step outdoors to summon a Prehistoric Mount!"
			elif kind == "escape_rope":
				var er_res := GameState.use_escape_rope(null, true)
				if bool(er_res.get("ok", false)):
					if AudioManager != null:
						AudioManager.play_world_sfx("conduit_recall")
					item_used.emit("escape_rope", -1)
					var target_sc := str(er_res.get("target_scene", "res://scenes/overworld/basalt_haven.tscn"))
					var par_m := get_parent()
					while par_m != null:
						if par_m.has_method("close_menu"):
							par_m.call("close_menu")
							break
						par_m = par_m.get_parent()
					close_popup()
					GameState.transition_to_scene(target_sc, "", 0.30)
				else:
					if AudioManager != null:
						AudioManager.play_ui_sfx("cancel")
					_feedback_lbl.text = str(er_res.get("message", "Can't use Escape Rope here!"))
			elif kind == "field_hunting":
				var res := GameState.use_field_hunting_item(str(item["id"]), false)
				if bool(res.get("ok", false)):
					if AudioManager != null:
						AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
					_feedback_lbl.text = str(res.get("notice", "Field item activated!"))
					item_used.emit(str(item["id"]), -1)
					_refresh_all()
				else:
					_feedback_lbl.text = "Could not activate item."
			else:
				_open_party_target_drawer("use", item)
		)
		row1.add_child(use_b)
		if _primary_action_btn == null:
			_primary_action_btn = use_b

	if not in_battle_mode and bool(item.get("can_give", false)):
		var is_primary_give := not allow_use
		var give_b := _make_primary_cta_btn("GIVE TO PARTY", "E") if is_primary_give else _make_btn("GIVE", false)
		give_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		give_b.pressed.connect(func() -> void:
			_open_party_target_drawer("give", item)
		)
		row1.add_child(give_b)
		if _primary_action_btn == null:
			_primary_action_btn = give_b

	if not in_battle_mode and holder_party_idx >= 0:
		var take_b := _make_btn("TAKE BACK", false)
		take_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_hi := holder_party_idx
		take_b.pressed.connect(func() -> void:
			var removed := GameState.unequip_held_item_to_bag(cap_hi, true)
			if not removed.is_empty():
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
				_feedback_lbl.text = "Returned %s to Bag!" % str(item["name"])
				_refresh_all()
		)
		row1.add_child(take_b)

	if bool(item.get("can_register", false)):
		var iid := str(item["id"])
		var is_reg := GameState != null and GameState.registered_key_item == iid
		var reg_b := _make_primary_cta_btn("UNREGISTER" if is_reg else "REGISTER", "E")
		reg_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reg_b.pressed.connect(func() -> void:
			if GameState != null:
				GameState.set_registered_key_item("" if is_reg else iid, false)
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
				_feedback_lbl.text = ("Unregistered %s" % str(item["name"])) if is_reg else ("Registered %s!" % str(item["name"]))
				_refresh_all()
		)
		row1.add_child(reg_b)
		if _primary_action_btn == null:
			_primary_action_btn = reg_b

	if row1.get_child_count() == 0:
		var info_p := PanelContainer.new()
		info_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_p.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(Color("#13141A"), Color("#4A3826"), 5, 3, 3, true))
		var info_lbl := Label.new()
		info_lbl.text = "AUTO-ACTIVE OR USED IN FIELD"
		info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(info_lbl, 5, MesozoicUIStyle.COL_MUTED_SAND)
		info_p.add_child(info_lbl)
		row1.add_child(info_p)


func _rebuild_catch_telemetry_panel(item: Dictionary, catch_pct: int) -> void:
	## Populates the Live Catch Telemetry sub-panel with a segmented color-coded Catch Odds Bar
	## and live modifier pills (BASE 1.0x / HP BONUS / WILD Lv.8 / STATUS / STUN).
	if not is_instance_valid(_telemetry_vbox):
		return
	for ch in _telemetry_vbox.get_children():
		_telemetry_vbox.remove_child(ch)
		ch.queue_free()

	_active_catch_pct = clampi(catch_pct, 0, 100)
	_active_catch_col = CaptureSystem.get_catch_chance_color(_active_catch_pct)

	if is_instance_valid(_telemetry_panel):
		var bd_col := MesozoicUIStyle.COL_BRONZE_BORDER.lerp(_active_catch_col, 0.40)
		_telemetry_panel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.make_chamfered_card_9slice(Color("#15161E"), bd_col, 5, 3, 3, false)
		)

	# Row A: LIVE CATCH TELEMETRY  |  48%
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	_telemetry_vbox.add_child(hdr)

	var t_lbl := Label.new()
	t_lbl.name = "TelemetryHeaderLabel"
	t_lbl.text = "LIVE CATCH TELEMETRY"
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(t_lbl, 4, MesozoicUIStyle.COL_MUTED_SAND)
	hdr.add_child(t_lbl)

	var pct_lbl := Label.new()
	pct_lbl.name = "TelemetryCatchPctLabel"
	pct_lbl.text = "%d%%" % _active_catch_pct
	pct_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(pct_lbl, 6, _active_catch_col)
	hdr.add_child(pct_lbl)

	# Row B: Segmented Color-Coded Catch Odds Bar (10 beveled stone segments!)
	var odds_bar := Control.new()
	odds_bar.name = "CatchOddsMeterBar"
	odds_bar.custom_minimum_size = Vector2(0.0, 8.0)
	odds_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	odds_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	odds_bar.draw.connect(_draw_catch_odds_bar.bind(odds_bar))
	_telemetry_vbox.add_child(odds_bar)

	# Row C: Quick Modifier Pills (e.g., [BASE 1.0x]  [HP BONUS]  [WILD Lv.8])
	var pills_row := HBoxContainer.new()
	pills_row.name = "CatchModifierPillsRow"
	pills_row.add_theme_constant_override("separation", 3)
	_telemetry_vbox.add_child(pills_row)

	var cinfo: Dictionary = item.get("catch_info", {}) as Dictionary
	var cid := PokeBallDatabase.normalize_ball_id(str(item.get("id", "poke_ball")))
	var orb_mult := float(cinfo.get("orb_mult", 1.0))
	var status_mult := float(cinfo.get("status_mult", 1.0))
	var hp_ratio := float(battle_target_info.get("hp_ratio", 1.0))
	var target_lv := int(battle_target_info.get("level", 1))
	var is_stun := bool(battle_target_info.get("is_stun_catch", false))

	# Pill 1: Ball Multiplier
	var p1_txt := "SURE 100%" if cid == "master_ball" else (("BALL %.1fx" % orb_mult) if orb_mult > 1.05 else "BASE 1.0x")
	var p1_col := Color("#C284FF") if cid == "master_ball" else (Color("#52D488") if orb_mult > 1.05 else MesozoicUIStyle.COL_AMBER_GOLD)
	pills_row.add_child(_make_telemetry_pill(p1_txt, p1_col))

	# Pill 2: HP / Status / Stun Bonus
	if is_stun:
		pills_row.add_child(_make_telemetry_pill("STUN 100%", Color("#52D488")))
	elif status_mult > 1.05:
		pills_row.add_child(_make_telemetry_pill("STATUS x%.1f" % status_mult, Color("#56C4F0")))
	elif hp_ratio < 0.96:
		pills_row.add_child(_make_telemetry_pill("HP BONUS", Color("#52D488")))
	else:
		pills_row.add_child(_make_telemetry_pill("FULL HP", Color("#B5A78C")))

	# Pill 3: Wild Target Level
	pills_row.add_child(_make_telemetry_pill("WILD Lv.%d" % target_lv, Color("#D6B472")))


func _rebuild_item_details_panel(item: Dictionary, holders: Array[String]) -> void:
	## Populates the structured Item Details sub-panel (EFFECT / CATEGORY / VALUE) outside battle or for non-Balls.
	if not is_instance_valid(_telemetry_vbox):
		return
	for ch in _telemetry_vbox.get_children():
		_telemetry_vbox.remove_child(ch)
		ch.queue_free()

	if is_instance_valid(_telemetry_panel):
		var bd_col := MesozoicUIStyle.COL_BRONZE_BORDER.lerp(_active_accent, 0.35)
		_telemetry_panel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.make_chamfered_card_9slice(Color("#15161E"), bd_col, 5, 3, 3, false)
		)

	var hdr := Label.new()
	hdr.name = "ItemDetailsHeaderLabel"
	hdr.text = "ITEM DETAILS"
	_style_label(hdr, 4, _active_accent.lightened(0.32))
	_telemetry_vbox.add_child(hdr)

	var eff_val := str(item.get("effect_short", "—")) if not item.is_empty() else "—"
	var cat_val := str(item.get("category", "—")) if not item.is_empty() else "—"
	if eff_val.to_upper() == "REVIVE AT LAB":
		eff_val = "LAB REVIVE"
	var paren_idx := cat_val.find(" (")
	if paren_idx > 0 and cat_val.length() > 11:
		cat_val = cat_val.substr(0, paren_idx).strip_edges()
	var pr := int(item.get("price", 0)) if not item.is_empty() else 0
	var val_str := GameState.format_pokedollars(pr) if pr > 0 else ("EQUIPPED" if not holders.is_empty() else "PRICELESS")

	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 3)
	_telemetry_vbox.add_child(grid)
	grid.add_child(_make_detail_stat_box("EFFECT", eff_val, _active_accent))
	grid.add_child(_make_detail_stat_box("CATEGORY", cat_val, MesozoicUIStyle.COL_BRONZE_LIGHT))
	grid.add_child(_make_detail_stat_box("VALUE", val_str, MesozoicUIStyle.COL_AMBER_GOLD))


func _make_detail_stat_box(title_txt: String, val_txt: String, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0.0, 24.0)
	p.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 3.0, 5.0, 3.0))
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	p.add_child(vb)
	var tl := Label.new()
	tl.text = title_txt
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(tl, 4, MesozoicUIStyle.COL_MUTED_SAND)
	vb.add_child(tl)
	var vl := Label.new()
	vl.text = val_txt.left(12)
	vl.clip_text = true
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(vl, 4, accent.lightened(0.36))
	vb.add_child(vl)
	return p


func _make_telemetry_pill(txt: String, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _make_micro_pill_style(accent.darkened(0.76), accent))
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(l, 4, accent.lightened(0.38))
	p.add_child(l)
	return p


func _make_micro_pill_style(_bg: Color, _border: Color) -> StyleBoxTexture:
	return MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 8.0, 2.5, 8.0, 2.5)


func _make_primary_cta_btn(label_text: String, key_str: String = "E") -> Button:
	## Prominent beveled 9-slice amber CTA button with an inset [E] keybind micro-badge.
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0.0, 18.0)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_chamfered_card_9slice(Color("#3C2710"), MesozoicUIStyle.COL_AMBER_GOLD, 6, 3, 3, false))
	btn.add_theme_stylebox_override("hover", MesozoicUIStyle.make_chamfered_card_9slice(Color("#4E3314"), MesozoicUIStyle.COL_AMBER_BRIGHT, 6, 3, 3, false))
	btn.add_theme_stylebox_override("focus", MesozoicUIStyle.make_chamfered_card_9slice(Color("#4E3314"), MesozoicUIStyle.COL_AMBER_BRIGHT, 6, 3, 3, false))
	btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.make_chamfered_card_9slice(Color("#2D1D0C"), MesozoicUIStyle.COL_AMBER_GOLD, 6, 3, 3, true))
	btn.add_theme_color_override("font_color", Color("#FFF3C8"))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.02, 0.92))
	btn.add_theme_constant_override("outline_size", 1)

	if not key_str.is_empty():
		var kb := PanelContainer.new()
		kb.name = "CTAKeybindBadge"
		kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kb.anchor_left = 1.0
		kb.anchor_right = 1.0
		kb.anchor_top = 0.5
		kb.anchor_bottom = 0.5
		kb.offset_left = -20.0
		kb.offset_right = -4.0
		kb.offset_top = -5.5
		kb.offset_bottom = 5.5
		var ksb := _make_micro_pill_style(Color("#141210"), MesozoicUIStyle.COL_AMBER_BRIGHT)
		ksb.content_margin_left = 2.0
		ksb.content_margin_right = 2.0
		ksb.content_margin_top = 0.5
		ksb.content_margin_bottom = 1.2
		kb.add_theme_stylebox_override("panel", ksb)
		btn.add_child(kb)
		var kl := Label.new()
		kl.text = "[%s]" % key_str
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(kl, 5, MesozoicUIStyle.COL_AMBER_BRIGHT)
		kb.add_child(kl)
	return btn


func _open_party_target_drawer(mode: String, item: Dictionary) -> void:
	if GameState.party.is_empty():
		_feedback_lbl.text = "No creatures in party!"
		return
	_party_target_mode = mode
	_party_target_item = item.duplicate(true)
	_party_drawer_title.text = ("GIVE %s TO:" if mode == "give" else "USE %s ON:") % str(item["name"]).to_upper().left(12)
	_refresh_party_target_list()

	_party_drawer_panel.visible = true
	if is_instance_valid(_drawer_tween):
		_drawer_tween.kill()
	if is_inside_tree():
		_party_drawer_panel.position = Vector2(-186.0, 30.0)
		_drawer_tween = create_tween()
		_drawer_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_drawer_tween.tween_property(_party_drawer_panel, "position:x", 12.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_party_drawer_panel.position = Vector2(12.0, 30.0)


func _close_party_target_drawer() -> void:
	_party_target_mode = ""
	_party_target_item = {}
	if is_instance_valid(_party_drawer_panel):
		_party_drawer_panel.visible = false


func _refresh_party_target_list() -> void:
	if not is_instance_valid(_party_drawer_list):
		return
	for ch in _party_drawer_list.get_children():
		_party_drawer_list.remove_child(ch)
		ch.queue_free()
	_drawer_buttons.clear()
	var prev_sel_party := clampi(selected_party_index, 0, maxi(0, GameState.party.size() - 1))
	var target_btns: Array[Control] = []
	var target_party_indices: Array[int] = []
	var target_kind := str(_party_target_item.get("kind", ""))
	var target_iid := str(_party_target_item.get("id", "")).strip_edges().to_lower()
	var is_tm_use := (_party_target_mode == "use" and target_kind == "tm")
	var is_evo_use := (_party_target_mode == "use" and (target_kind == "evo_relic" or target_kind == "plate_relic"))
	var is_med_use := (_party_target_mode == "use" and (target_kind == "recovery" or target_kind == "berry"))
	var tm_move_sel := str(_party_target_item.get("move_id", "")).strip_edges().to_lower()
	var med_spec: Dictionary = {}
	if is_med_use:
		if target_kind == "berry":
			med_spec = GameState.BERRIES.get(target_iid, {}) as Dictionary
		else:
			med_spec = GameState.RECOVERY_ITEMS.get(target_iid, GameState.BOTANY_ITEMS.get(target_iid, {})) as Dictionary
	var med_is_revive := bool(med_spec.get("revive", false))
	var med_heal := int(med_spec.get("heal", med_spec.get("heal_hp", med_spec.get("heal_flat", 0))))
	if med_heal <= 0 and float(med_spec.get("heal_pct", 0.0)) > 0.0:
		med_heal = 1
	var med_cures := bool(med_spec.get("cure_status", false)) or not (med_spec.get("cures_statuses", []) as Array).is_empty()
	var med_restores_pp := bool(med_spec.get("restores_pp", false))
	var med_is_exp := bool(med_spec.get("level_up", false)) or int(med_spec.get("exp_grant", 0)) > 0

	for i in range(GameState.party.size()):
		var mon: Dictionary = GameState.party[i]
		var is_egg := bool(mon.get("is_egg", false))
		var hp := int(mon.get("hp", 0))
		var mhp := maxi(1, int(mon.get("max_hp", 1)))
		var parsed_st := ArenaBattler.parse_status_value(mon.get("status", 0))
		var st_raw := ArenaBattler.status_to_string(parsed_st).strip_edges().to_upper()
		var badge_txt := ""
		var badge_col := MesozoicUIStyle.COL_MUTED_SAND
		var row_disabled := is_egg

		if is_tm_use and not is_egg:
			var mon_moves: Array = mon.get("moves", []) as Array if mon.get("moves") is Array else []
			var sp_id_m := str(mon.get("species_id", "")).strip_edges().to_lower()
			if mon_moves.has(tm_move_sel):
				badge_txt = "LEARNED"
				badge_col = Color("#82C8F4")
				row_disabled = true
			elif GameState.can_species_learn_tm(sp_id_m, target_iid) and int(mon.get("level", 1)) < GameState.move_training_level(tm_move_sel):
				badge_txt = "LV %d" % GameState.move_training_level(tm_move_sel)
				badge_col = Color("#FFC475")
				row_disabled = true
			elif GameState.can_member_learn_tm(mon, target_iid):
				badge_txt = "ABLE"
				badge_col = Color("#58E088")
			else:
				badge_txt = "NOT ABLE"
				badge_col = Color("#B87070")
				row_disabled = true
		elif is_evo_use and not is_egg:
			var can_evo := false
			if target_kind == "plate_relic":
				can_evo = GameState.can_use_plate_on_ambree(i, target_iid)
			else:
				can_evo = GameState.can_use_evolution_relic(i, target_iid)
				if not can_evo and AmbreeEvolutionDB.is_ambree_direct_item(target_iid):
					can_evo = GameState.can_use_plate_on_ambree(i, target_iid)
				if not can_evo and TyranidSpeciesDB.is_tyranid_evolution_item(target_iid):
					var t_sp := str(mon.get("species_id", "")).strip_edges().to_lower()
					var t_lv := int(mon.get("level", 1))
					can_evo = (not bool(mon.get("is_fused", false))) and not TyranidSpeciesDB.get_item_evolution(t_sp, target_iid, t_lv).is_empty()
			if can_evo:
				badge_txt = "ABLE"
				badge_col = Color("#58E088")
			else:
				badge_txt = "NO USE"
				badge_col = Color("#988A78")
				row_disabled = true
		elif is_med_use and not is_egg and not med_is_exp:
			if med_is_revive:
				if hp <= 0:
					badge_txt = "ABLE"
					badge_col = Color("#58E088")
				else:
					badge_txt = "OK"
					badge_col = Color("#8E96A4")
			elif hp <= 0:
				# Red StatusBadge_FNT is already shown; no duplicate FNT text label needed
				badge_txt = ""
			elif med_cures and not st_raw.is_empty():
				var st_lo := st_raw.to_lower()
				var c_filt: Array = med_spec.get("cure_filter", []) as Array
				var b_filt: Array = med_spec.get("cures_statuses", []) as Array
				var can_cure_this := (c_filt.is_empty() and b_filt.is_empty()) or c_filt.has(st_lo) or b_filt.has(st_lo)
				if can_cure_this:
					badge_txt = "CURE"
					badge_col = Color("#58E088")
				elif med_heal > 0 and hp < mhp:
					badge_txt = "HEAL"
					badge_col = Color("#58E088")
			elif med_heal > 0 and hp < mhp:
				badge_txt = "HEAL"
				badge_col = Color("#58E088")
			elif med_restores_pp and battle_pp_restore_check.is_valid() and bool(battle_pp_restore_check.call(i)):
				badge_txt = "PP"
				badge_col = Color("#6AE4FF")
			elif med_heal > 0 and hp >= mhp and not med_cures:
				badge_txt = "FULL"
				badge_col = Color("#8E96A4")

		var b := Button.new()
		b.name = "BagPartyTarget_%d" % i
		b.custom_minimum_size = Vector2(0.0, 24.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = row_disabled
		b.text = ""
		b.add_theme_stylebox_override("normal", MesozoicUIStyle.make_chamfered_card_9slice(Color("#1A1B20"), MesozoicUIStyle.COL_BRONZE_BORDER, 3, 2, 2, false))
		b.add_theme_stylebox_override("hover", MesozoicUIStyle.make_chamfered_card_9slice(Color("#2D2216"), MesozoicUIStyle.COL_AMBER_GOLD, 3, 2, 2, false))
		b.add_theme_stylebox_override("focus", MesozoicUIStyle.make_chamfered_card_9slice(Color("#2D2216"), MesozoicUIStyle.COL_AMBER_GOLD, 3, 2, 2, false))
		b.add_theme_stylebox_override("disabled", MesozoicUIStyle.make_chamfered_card_9slice(Color("#121318"), Color("#3E342A"), 3, 2, 2, true))

		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 3.0
		hb.offset_right = -4.0
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 4)
		b.add_child(hb)

		var ico_wrap := Control.new()
		ico_wrap.custom_minimum_size = Vector2(18.0, 18.0)
		ico_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ico_wrap)

		var ico := TextureRect.new()
		ico.set_anchors_preset(Control.PRESET_FULL_RECT)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		FusionSpriteBuilder.apply_creature_icon(ico, mon)
		ico_wrap.add_child(ico)

		var is_sh_mon := (not is_egg) and bool(mon.get("is_shiny", mon.get("shiny", false)))
		if is_sh_mon:
			var sh_star := TextureRect.new()
			sh_star.name = "BagPartyShinyStar"
			sh_star.texture = PaleodexNewEntryUI._make_gold_star_icon()
			sh_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sh_star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			sh_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sh_star.position = Vector2(0.0, 0.0)
			sh_star.custom_minimum_size = Vector2(7.0, 7.0)
			sh_star.size = Vector2(7.0, 7.0)
			ico_wrap.add_child(sh_star)

		var ivb := VBoxContainer.new()
		ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ivb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ivb.add_theme_constant_override("separation", 1)
		hb.add_child(ivb)

		var top_r := HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_theme_constant_override("separation", 3)
		ivb.add_child(top_r)

		var nm_str := "FOSSIL EGG" if is_egg else "%s%s Lv%d" % [("★" if is_sh_mon else ""), str(mon.get("display_name", "?")).left(9), int(mon.get("level", 1))]
		var top_l := Label.new()
		top_l.text = nm_str
		top_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_l.clip_text = true
		top_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(top_l, 5, Color("#FF746A") if (not is_egg and hp <= 0) else MesozoicUIStyle.COL_CREAM_TEXT)
		top_r.add_child(top_l)

		if not is_egg and (hp <= 0 or not st_raw.is_empty()):
			var st_badge := HD2DMenuIcons.make_status_badge_node("FNT" if hp <= 0 else st_raw, pixel_font, true)
			if st_badge != null:
				top_r.add_child(st_badge)

		if not badge_txt.is_empty():
			var bd_l := Label.new()
			bd_l.name = "DrawerCompatBadge"
			bd_l.text = badge_txt
			bd_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_label(bd_l, 4, badge_col)
			top_r.add_child(bd_l)

		if not is_egg:
			var hp_r := HBoxContainer.new()
			hp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hp_r.add_theme_constant_override("separation", 3)
			ivb.add_child(hp_r)

			var hp_ratio := clampf(float(hp) / float(mhp), 0.0, 1.0)
			var hp_col := Color("#4AE078") if hp_ratio > 0.50 else (Color("#FFD24C") if hp_ratio > 0.20 else Color("#F2524C"))
			var hp_bar := ProgressBar.new()
			hp_bar.name = "DrawerPartyHpBar"
			hp_bar.min_value = 0.0
			hp_bar.max_value = float(mhp)
			hp_bar.value = float(hp)
			hp_bar.show_percentage = false
			hp_bar.custom_minimum_size = Vector2(46.0, 4.0)
			hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bg_sb := StyleBoxFlat.new()
			bg_sb.bg_color = Color("#0A0B0F")
			bg_sb.border_color = Color("#5A432A")
			bg_sb.set_border_width_all(1)
			bg_sb.anti_aliasing = false
			var fg_sb := StyleBoxFlat.new()
			fg_sb.bg_color = hp_col
			fg_sb.anti_aliasing = false
			hp_bar.add_theme_stylebox_override("background", bg_sb)
			hp_bar.add_theme_stylebox_override("fill", fg_sb)
			hp_r.add_child(hp_bar)

			var held := str(mon.get("held_item", "")).replace("_", " ").capitalize()
			var sub_l := Label.new()
			sub_l.text = ("%d/%d" % [hp, mhp]) if _party_target_mode != "give" else (held.left(9) if not held.is_empty() else "NO ITEM")
			sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_label(sub_l, 4, MesozoicUIStyle.COL_MUTED_SAND)
			hp_r.add_child(sub_l)

		var p_idx := i
		b.pressed.connect(func() -> void: _apply_item_to_party_slot(p_idx))
		_party_drawer_list.add_child(b)
		if not b.disabled:
			target_btns.append(b)
			_drawer_buttons.append(b)
			target_party_indices.append(i)

	if not target_btns.is_empty():
		UIFocusHelper.ensure_focus_mode_all(target_btns)
		UIFocusHelper.wire_vertical_list(target_btns, true)
		var restore_pos := target_party_indices.find(prev_sel_party)
		_drawer_sel_idx = restore_pos if restore_pos >= 0 else 0
		(target_btns[_drawer_sel_idx] as Button).grab_focus()
	else:
		_drawer_sel_idx = 0


func _apply_item_to_party_slot(party_idx: int) -> void:
	selected_party_index = party_idx
	var item := _party_target_item
	var iid := str(item.get("id", ""))
	var kind := str(item.get("kind", ""))
	var ok := false
	var msg := ""

	if party_idx >= 0 and party_idx < GameState.party.size() and bool((GameState.party[party_idx] as Dictionary).get("is_egg", false)):
		_feedback_lbl.text = "Can't use items on an unhatched Fossil Egg!"
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -4.0)
		return

	if _party_target_mode == "give":
		var res := GameState.equip_held_item_from_bag(party_idx, iid, true)
		ok = bool(res.get("ok", false))
		msg = ("Gave %s to %s!" % [str(item["name"]), _target_name()]) if ok else "Could not equip item."
	else:
		if in_battle_mode and kind == "recovery":
			var b_rec: Dictionary = GameState.RECOVERY_ITEMS.get(iid.strip_edges().to_lower(), {}) as Dictionary
			if bool(b_rec.get("level_up", false)) or int(b_rec.get("exp_grant", 0)) > 0:
				_feedback_lbl.text = "Can't use EXP Candies mid-battle!"
				_close_party_target_drawer()
				return
		if in_battle_mode and kind in ["recovery", "berry"]:
			if not battle_medicine_allowed:
				_feedback_lbl.text = battle_medicine_block_reason if not battle_medicine_block_reason.is_empty() else "Medicine locked in competitive battle!"
				_close_party_target_drawer()
				return
			if battle_medicine_uses_left == 0:
				_feedback_lbl.text = "Battle Medicine cap reached (0/%d)!" % maxi(1, battle_medicine_cap)
				_close_party_target_drawer()
				return
			if battle_medicine_cooldown_left > 0.05:
				_feedback_lbl.text = "Medicine on cooldown (%.1fs left)!" % battle_medicine_cooldown_left
				_close_party_target_drawer()
				return
		match kind:
			"recovery":
				var needs_pp := battle_pp_restore_check.is_valid() and bool(battle_pp_restore_check.call(party_idx))
				var res := GameState.use_recovery_item(party_idx, iid, true, needs_pp)
				ok = bool(res.get("ok", false))
				if ok and int(res.get("exp_gained", 0)) > 0:
					var lv_g := int(res.get("levels_gained", 0))
					msg = ("%s +%d EXP%s!" % [_target_name(), int(res.get("exp_gained", 0)), (" (Lv.%d!)" % int(res.get("new_level", 1))) if lv_g > 0 else ""])
				elif not ok and str(res.get("reason", "")) == "level_cap_reached":
					msg = "%s is already at the Level Cap (Lv.%d)!" % [_target_name(), int(res.get("level_cap", GameState.get_current_level_cap()))]
				else:
					msg = ("Used %s on %s!" % [str(item["name"]), _target_name()]) if ok else "No effect on %s." % _target_name()
			"berry":
				var res := GameState.use_berry_item(party_idx, iid, true)
				ok = bool(res.get("ok", false))
				msg = ("Fed %s to %s!" % [str(item["name"]), _target_name()]) if ok else "No effect on %s." % _target_name()
			"vitamin":
				var res := GameState.use_vitamin(party_idx, iid, true)
				ok = bool(res.get("ok", false))
				if ok:
					msg = "%s +%d EVs!" % [_target_name(), int(res.get("gained", 0))]
				elif str(res.get("reason", "")) == "minimal_grinding_active":
					msg = "Minimal Grinding ON (EVs disabled)!"
				else:
					msg = "EVs already capped!"
			"ev_berry":
				var res := GameState.use_ev_berry(party_idx, iid, true)
				ok = bool(res.get("ok", false))
				if ok:
					msg = "Trimmed -%d EVs!" % int(res.get("reduced", 0))
				elif str(res.get("reason", "")) == "minimal_grinding_active":
					msg = "Minimal Grinding ON (EVs disabled)!"
				else:
					msg = "Already at 0 EVs."
			"mint":
				var res := GameState.apply_nature_mint(party_idx, iid, true)
				ok = bool(res.get("ok", false))
				msg = ("Applied %s to %s!" % [str(item["name"]), _target_name()]) if ok else "Nature already active!"
			"ability_capsule":
				var res := GameState.apply_ability_capsule(party_idx, "", true)
				ok = bool(res.get("ok", false))
				msg = ("Ability -> %s!" % str(res.get("new_ability", "")).replace("_", " ").to_upper()) if ok else "No alternate ability."
			"ability_patch":
				var res := GameState.apply_ability_patch(party_idx, "", true)
				ok = bool(res.get("ok", false))
				msg = ("Hidden Ability unlocked!") if ok else "Already has Hidden Ability."
			"bottle_cap":
				var mon_bc: Dictionary = GameState.party[party_idx]
				var ivs_bc: Dictionary = mon_bc.get("ivs", {}) as Dictionary if mon_bc.get("ivs") is Dictionary else {}
				var best_sk: String = "atk"
				var low_v: int = 99
				for sk in GameState.EV_STAT_KEYS:
					var cur_iv := int(ivs_bc.get(sk, 15))
					if cur_iv < 31 and cur_iv < low_v:
						low_v = cur_iv
						best_sk = sk
				var res := GameState.apply_amber_bottle_cap(party_idx, best_sk, false, true)
				ok = bool(res.get("ok", false))
				if ok:
					msg = "Hyper Trained %s's %s IV to 31!" % [_target_name(), best_sk.to_upper()]
				elif str(res.get("reason", "")) == "minimal_grinding_active":
					msg = "Minimal Grinding ON (IVs already 31)!"
				else:
					msg = "%s already has max IVs!" % _target_name()
			"gold_bottle_cap":
				var res := GameState.apply_amber_bottle_cap(party_idx, "atk", true, true)
				ok = bool(res.get("ok", false))
				if ok:
					msg = "Hyper Trained ALL 6 IVs of %s to 31!" % _target_name()
				elif str(res.get("reason", "")) == "minimal_grinding_active":
					msg = "Minimal Grinding ON (IVs already 31)!"
				else:
					msg = "%s already has 6x31 IVs!" % _target_name()
			"evo_relic":
				var res := GameState.use_evolution_relic(party_idx, iid, false, pixel_font)
				ok = bool(res.get("ok", false))
				msg = ("Activated %s!" % str(item["name"])) if ok else "%s cannot evolve with this." % _target_name()
				if ok:
					item_used.emit(iid, party_idx)
					close_popup()
					return
			"plate_relic":
				var res := GameState.use_plate_on_ambree(party_idx, iid, false, pixel_font)
				ok = bool(res.get("ok", false))
				msg = ("Resonated %s -> %s!" % [str(item["name"]), str(res.get("target_name", ""))]) if ok else "%s cannot resonate with this Plate." % _target_name()
				if ok:
					item_used.emit(iid, party_idx)
					close_popup()
					return
			"tm":
				_close_party_target_drawer()
				await _on_teach_tm_pressed(iid, str(item.get("move_id", "")))
				return
			"fusion_reverser":
				var rres := GameState.reverse_party_fusion(party_idx, false, true)
				ok = bool(rres.get("ok", false))
				msg = ("Reversed into %s!" % str(rres.get("display_name", "Fusion")).to_upper()) if ok else "%s is not a dual fusion." % _target_name()

	if ok:
		if AudioManager != null:
			AudioManager.play_sfx("stat_up" if _party_target_mode == "use" else "ui_confirm", 0.02, -2.0)
		item_used.emit(iid, party_idx)
	_feedback_lbl.text = msg
	if int(GameState.bag.get(iid, 0)) <= 0 or _party_target_mode == "give":
		_close_party_target_drawer()
	_refresh_all()


func _on_teach_tm_pressed(tm_id: String, move_id: String) -> void:
	if _busy:
		return
	_busy = true
	var learned: bool = await GameState.teach_tm_or_tutor_move(selected_party_index, move_id, pixel_font, tm_id)
	_busy = false
	if learned:
		_feedback_lbl.text = "%s learned %s!" % [_target_name(), move_id.replace("_", " ").to_upper()]
		item_used.emit(tm_id, selected_party_index)
	else:
		_feedback_lbl.text = "Did not teach %s." % move_id.replace("_", " ").to_upper()
	_refresh_all()


func use_cosmic_meteorite_from_bag(auto_save: bool = true) -> Dictionary:
	## Triggers the carved-bronze DeoxysFormModal directly from BagUI / BagPopup anywhere in the overworld!
	if in_battle_mode:
		return { "ok": false, "reason": "in_battle", "message": "Can't shift Deoxys Formes mid-battle!" }
	if GameState == null or not GameState.has_cosmic_meteorite():
		return { "ok": false, "reason": "not_owned", "message": "You don't possess the Cosmic Meteorite." }
	var p_idx := GameState.find_party_deoxys_index()
	if p_idx < 0:
		return { "ok": false, "reason": "no_deoxys_in_party", "message": "Place Deoxys in your active party to shift Formes!" }
	var modal_ps := load("res://ui/DeoxysFormModal.tscn") as PackedScene
	if modal_ps == null:
		return { "ok": false, "reason": "missing_modal", "message": "Forme resonance module unavailable." }
	var modal := modal_ps.instantiate() as DeoxysFormModal
	modal.configure(p_idx, "COSMIC METEORITE · BAG", auto_save)
	_busy = true
	var host: Node = get_parent() if is_instance_valid(get_parent()) else self
	host.add_child(modal)
	modal.form_changed.connect(func(_idx: int, _old_f: String, new_f: String) -> void:
		var lbl := str(DeoxysFormDB.get_form_data(new_f).get("form_label", new_f))
		if is_instance_valid(_feedback_lbl):
			_feedback_lbl.text = "Deoxys shifted into %s!" % lbl
		_refresh_all()
	)
	modal.closed.connect(func() -> void:
		_busy = false
		_refresh_all()
	)
	if AudioManager != null:
		AudioManager.play_sfx("menu_open", 0.08, -2.0)
	return { "ok": true, "party_index": p_idx, "modal": modal }


func use_legendary_toggle_from_bag(key_item_id: String, auto_save: bool = true) -> Dictionary:
	if in_battle_mode:
		return { "ok": false, "message": "Can't toggle forms mid-battle!" }
	var eligible := LegendaryFormManager.find_party_indices_for_toggle_item(key_item_id, GameState)
	if eligible.is_empty():
		return { "ok": false, "message": "No compatible Legendary or Mythical partner in your active party!" }
	var res := LegendaryFormManager.toggle_party_member_with_key_item(eligible[0], key_item_id, auto_save, GameState)
	if bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("shiny_chime", 0.04, -2.0)
		res["message"] = "Transformed into %s!" % str(res.get("display_name", "Alternate Forme"))
	return res


func use_legendary_fusion_from_bag(key_item_id: String, auto_save: bool = true) -> Dictionary:
	if in_battle_mode:
		return { "ok": false, "message": "Can't fuse or separate Legendaries mid-battle!" }
	var modal_ps := load("res://ui/LegendaryFusionModal.tscn") as PackedScene
	if modal_ps == null:
		return { "ok": false, "message": "Legendary Fusion module unavailable." }
	var modal := modal_ps.instantiate() as LegendaryFusionModal
	modal.configure(key_item_id, auto_save)
	_busy = true
	var host: Node = get_parent() if is_instance_valid(get_parent()) else self
	host.add_child(modal)
	modal.fusion_completed.connect(func(res: Dictionary) -> void:
		if is_instance_valid(_feedback_lbl):
			_feedback_lbl.text = "Fused into %s!" % str(res.get("display_name", "Fused Form"))
		_refresh_all()
	)
	modal.separation_completed.connect(func(res: Dictionary) -> void:
		if is_instance_valid(_feedback_lbl):
			_feedback_lbl.text = "Separated %s cleanly!" % str(res.get("donor_species_id", "Partner")).capitalize()
		_refresh_all()
	)
	modal.closed.connect(func() -> void:
		_busy = false
		_refresh_all()
	)
	if AudioManager != null:
		AudioManager.play_sfx("menu_open", 0.08, -2.0)
	return { "ok": true, "modal": modal }


func use_fusion_splicer_from_bag(splicer_id: String = "dna_splicer") -> Dictionary:
	## Opens the Infinite Fusion FuseCruciblePopup directly from your Bag anywhere in the overworld!
	if in_battle_mode:
		return { "ok": false, "message": "Can't use Splicers mid-battle!" }
	var eligible_cnt := 0
	for pm in GameState.party:
		if pm is Dictionary and not bool((pm as Dictionary).get("is_egg", false)) and not bool((pm as Dictionary).get("is_fused", false)) and not bool((pm as Dictionary).get("is_triple_fused", false)):
			eligible_cnt += 1
	if eligible_cnt < 2:
		return { "ok": false, "message": "Need at least 2 unfused creatures in your party to splice!" }
	var crucible := FuseCruciblePopup.new()
	crucible.pixel_font = pixel_font
	_busy = true
	if is_instance_valid(_shell_panel):
		_shell_panel.visible = false
	var host: Node = get_parent() if is_instance_valid(get_parent()) else self
	host.add_child(crucible)
	var clean_id := splicer_id.strip_edges().to_lower()
	crucible.preserve_higher_level = (clean_id == "prime_splicer")
	var is_infinite: bool = (clean_id == "infinite_resonance_splicers") or (GameState != null and (GameState.has_infinite_splicers() or int(GameState.bag.get("infinite_resonance_splicers", 0)) > 0))
	crucible.fusion_completed.connect(func(_pidx: int, creature: Dictionary) -> void:
		if bool(creature.get("is_triple_fused", false)):
			if is_instance_valid(_feedback_lbl):
				_feedback_lbl.text = "Tri-Core Spliced %s!" % str(creature.get("display_name", "Fusion")).to_upper()
			return
		if not is_infinite and GameState != null and int(GameState.bag.get(clean_id, 0)) > 0:
			GameState.remove_item(clean_id, 1, false)
		if is_instance_valid(_feedback_lbl):
			_feedback_lbl.text = "Spliced %s!" % str(creature.get("display_name", "Fusion")).to_upper()
		if not is_infinite and GameState != null and int(GameState.bag.get(clean_id, 0)) <= 0 and is_instance_valid(crucible):
			crucible.call_deferred("close_popup")
	)
	crucible.closed.connect(func() -> void:
		_busy = false
		if is_instance_valid(_shell_panel):
			_shell_panel.visible = true
		_refresh_all()
	)
	if AudioManager != null:
		AudioManager.play_sfx("pc_boot", 0.02, -1.0)
	return { "ok": true, "popup": crucible }


func _try_toggle_bicycle_from_bag() -> Dictionary:
	if not is_inside_tree() or get_tree() == null:
		return { "ok": false, "message": "Not in overworld." }
	var p_raw := get_tree().get_first_node_in_group("player")
	if p_raw is OverworldPlayer and is_instance_valid(p_raw):
		var p_obj := p_raw as OverworldPlayer
		if p_obj.is_in_indoor_scene():
			return p_obj.toggle_bicycle()
		var par := get_parent()
		while par != null:
			if par.has_method("close_menu"):
				par.call("close_menu")
				break
			par = par.get_parent()
		return p_obj.toggle_bicycle()
	return { "ok": false, "message": "Can't use the Bicycle right now." }


func _try_cast_rod_from_bag(rod_id: String) -> bool:
	if not is_inside_tree() or get_tree() == null:
		return false
	for z in get_tree().get_nodes_in_group("overworld_zones"):
		if not is_instance_valid(z) or not z.has_method("try_start_fishing_from_player"):
			continue
		var pl: Variant = z.get("player") if "player" in z else null
		if pl is OverworldPlayer and is_instance_valid(pl):
			var p_obj := pl as OverworldPlayer
			var water_pt: Variant = z.call("get_fishing_water_point", p_obj) if z.has_method("get_fishing_water_point") else Vector2.INF
			if water_pt is Vector2 and (water_pt as Vector2).is_finite():
				var par := get_parent()
				while par != null:
					if par.has_method("close_menu"):
						par.call("close_menu")
						break
					par = par.get_parent()
				z.call_deferred("try_start_fishing_from_player", p_obj, rod_id)
				return true
	return false


func _target_name() -> String:
	if selected_party_index >= 0 and selected_party_index < GameState.party.size():
		return str(GameState.party[selected_party_index].get("display_name", "PARTNER")).to_upper()
	return "PARTNER"


func _make_btn(label_text: String, primary: bool = false) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 5)
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.make_chamfered_card_9slice(
		MesozoicUIStyle.COL_BASALT_HOVER if primary else MesozoicUIStyle.COL_BASALT_RAISED,
		MesozoicUIStyle.COL_AMBER_GOLD if primary else MesozoicUIStyle.COL_BRONZE_BORDER,
		5, 2, 2, false
	))
	btn.add_theme_stylebox_override("hover", MesozoicUIStyle.make_chamfered_card_9slice(
		MesozoicUIStyle.COL_BASALT_HOVER.lightened(0.08), MesozoicUIStyle.COL_AMBER_BRIGHT, 5, 2, 2, false
	))
	btn.add_theme_stylebox_override("focus", MesozoicUIStyle.make_chamfered_card_9slice(
		MesozoicUIStyle.COL_BASALT_HOVER.lightened(0.08), MesozoicUIStyle.COL_AMBER_BRIGHT, 5, 2, 2, false
	))
	btn.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if primary else MesozoicUIStyle.COL_CREAM_TEXT)
	return btn


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
