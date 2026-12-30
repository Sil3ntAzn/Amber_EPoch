class_name ApricornCraftShopPopup
extends CanvasLayer

## Carved-Bronze Two-Pane Apricorn Ball-Crafting Workbench UI
## (res://ui/apricorn_craft_shop_popup.gd).
##
## Strictly displays the 7 canonical Apricorn Balls using res://assets/ui/paleo_tech/
## 9-slice StyleBoxTexture frames (ZERO StyleBoxFlat, TEXTURE_FILTER_NEAREST):
##   - Left Pane: Recipe list (`plaque_slate_row` / `plaque_amber_selected` + golden pointer)
##   - Right Pane: Recessed preview bezel (`portrait_bezel_bronze` / `portrait_bezel_amber`),
##     Apricorn ingredients + stock count, resulting Ball sprite, catch-rate bonus,
##     and tactile crimson-bronze `CRAFT` button with anvil + sparkle SFX.

signal closed
signal ball_crafted(ball_id: String, qty: int)

@export var pixel_font: Font
@export var shop_title: String = "APRICORN BALL WORKBENCH"

const CRAFT_QUANTITIES: Array[int] = [1, 3, 5]

var _wallet_lbl: Label = null
var _list_scroll: ScrollContainer = null
var _list_box: VBoxContainer = null
var _feedback_lbl: Label = null
var _displayed_ball_ids: Array[String] = []
var _recipes_cache: Array[Dictionary] = []
var _craft_qty_idx: int = 0
var _qty_btns: Array[Button] = []
var _craft_btns: Array[Button] = []
var _row_buttons: Array[Button] = []
var _selected_row_idx: int = 0

# Right Workbench Preview Controls
var _preview_bezel: PanelContainer = null
var _preview_ball_tex: TextureRect = null
var _preview_sparkle_lbl: Label = null
var _preview_name_lbl: Label = null
var _preview_bag_lbl: Label = null
var _preview_apricorn_swatch: ColorRect = null
var _preview_apricorn_lbl: Label = null
var _preview_fee_lbl: Label = null
var _preview_desc_lbl: Label = null
var _preview_craft_btn: Button = null
var _preview_buy_apri_btn: Button = null


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	_refresh_rows()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_shop()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_W, KEY_UP:
					get_viewport().set_input_as_handled()
					_step_selection(-1)
				KEY_S, KEY_DOWN:
					get_viewport().set_input_as_handled()
					_step_selection(1)
				KEY_A, KEY_LEFT:
					get_viewport().set_input_as_handled()
					set_craft_quantity_index((_craft_qty_idx - 1 + CRAFT_QUANTITIES.size()) % CRAFT_QUANTITIES.size())
				KEY_D, KEY_RIGHT, KEY_TAB:
					get_viewport().set_input_as_handled()
					set_craft_quantity_index((_craft_qty_idx + 1) % CRAFT_QUANTITIES.size())
				KEY_E, KEY_ENTER, KEY_KP_ENTER:
					if is_instance_valid(_preview_craft_btn) and not _preview_craft_btn.disabled:
						get_viewport().set_input_as_handled()
						_preview_craft_btn.pressed.emit()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					close_shop()
				JOY_BUTTON_DPAD_UP:
					get_viewport().set_input_as_handled()
					_step_selection(-1)
				JOY_BUTTON_DPAD_DOWN:
					get_viewport().set_input_as_handled()
					_step_selection(1)
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
					get_viewport().set_input_as_handled()
					set_craft_quantity_index((_craft_qty_idx - 1 + CRAFT_QUANTITIES.size()) % CRAFT_QUANTITIES.size())
				JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
					get_viewport().set_input_as_handled()
					set_craft_quantity_index((_craft_qty_idx + 1) % CRAFT_QUANTITIES.size())
				JOY_BUTTON_A:
					if is_instance_valid(_preview_craft_btn) and not _preview_craft_btn.disabled:
						get_viewport().set_input_as_handled()
						_preview_craft_btn.pressed.emit()


func _step_selection(delta: int) -> void:
	if _displayed_ball_ids.is_empty():
		return
	select_recipe_index(posmod(_selected_row_idx + delta, _displayed_ball_ids.size()))


func select_recipe_index(idx: int) -> void:
	if _displayed_ball_ids.is_empty():
		return
	_selected_row_idx = clampi(idx, 0, _displayed_ball_ids.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	_refresh_rows()
	if _selected_row_idx < _row_buttons.size() and is_instance_valid(_row_buttons[_selected_row_idx]) and is_instance_valid(_list_scroll):
		_list_scroll.ensure_control_visible(_row_buttons[_selected_row_idx])


func set_craft_quantity_index(idx: int) -> void:
	_craft_qty_idx = clampi(idx, 0, CRAFT_QUANTITIES.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_rows()


func get_active_craft_quantity() -> int:
	return CRAFT_QUANTITIES[clampi(_craft_qty_idx, 0, CRAFT_QUANTITIES.size() - 1)]


func close_shop() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func get_displayed_ball_ids() -> Array[String]:
	return _displayed_ball_ids.duplicate()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "ApricornCraftRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_theme(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.72)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "ApricornWorkshopPanel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 6.0, 8.0, 6.0))
	margin.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	# --- TOP CARVED-BRONZE HEADER BAR ---
	var hdr_bar := PanelContainer.new()
	hdr_bar.name = "WorkbenchHeaderBar"
	hdr_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(hdr_bar)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	hdr_bar.add_child(hdr)

	var hdr_ic := TextureRect.new()
	hdr_ic.texture = PokeBallDatabase.get_ball_icon("fast_ball", 10, false)
	hdr_ic.custom_minimum_size = Vector2(10.0, 10.0)
	hdr_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hdr_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(hdr_ic)

	var title_lbl := Label.new()
	title_lbl.text = shop_title
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(title_lbl, 8, MesozoicUIStyle.COL_AMBER_BRIGHT)
	hdr.add_child(title_lbl)

	var wallet_pill := PanelContainer.new()
	wallet_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wallet_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.0, 5.0, 1.0))
	hdr.add_child(wallet_pill)

	_wallet_lbl = Label.new()
	_wallet_lbl.text = GameState.format_pokedollars(GameState.wallet)
	_style_lbl(_wallet_lbl, 6, Color("#FFE084"))
	wallet_pill.add_child(_wallet_lbl)

	var close_btn := Button.new()
	close_btn.name = "CloseWorkbenchBtn"
	close_btn.text = "CLOSE [ESC]"
	close_btn.custom_minimum_size = Vector2(64.0, 15.0)
	close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(close_btn, pixel_font, 5, false, true)
	close_btn.pressed.connect(close_shop)
	hdr.add_child(close_btn)

	# --- SUBTITLE & BATCH SELECTOR STRIP ---
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 4)
	vb.add_child(sub_row)

	var sub := Label.new()
	sub.text = "7 Canonical Apricorn Balls · Select a blueprint to inspect & forge."
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(sub, 5, MesozoicUIStyle.COL_MUTED_SAND)
	sub_row.add_child(sub)

	var qty_lbl := Label.new()
	qty_lbl.text = "BATCH:"
	_style_lbl(qty_lbl, 5, MesozoicUIStyle.COL_AMBER_GOLD)
	sub_row.add_child(qty_lbl)

	_qty_btns.clear()
	for qi in range(CRAFT_QUANTITIES.size()):
		var qv := CRAFT_QUANTITIES[qi]
		var qb := Button.new()
		qb.name = "CraftQtyBtn_x%d" % qv
		qb.text = "x%d" % qv
		qb.custom_minimum_size = Vector2(22.0, 14.0)
		qb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(qb, pixel_font, 5, qi == _craft_qty_idx, false)
		var cap_qi := qi
		qb.pressed.connect(func() -> void: set_craft_quantity_index(cap_qi))
		sub_row.add_child(qb)
		_qty_btns.append(qb)

	# --- TWO-PANE WORKBENCH SPLIT (LEFT: RECIPE LIST | RIGHT: RECESSED PREVIEW BEZEL) ---
	var split := HBoxContainer.new()
	split.name = "WorkbenchSplit"
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 6)
	vb.add_child(split)

	# Left Pane: Scrollable Recipe Plaques (~57% width)
	var list_tray := PanelContainer.new()
	list_tray.name = "RecipeListTray"
	list_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_tray.size_flags_stretch_ratio = 1.26
	list_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	list_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 4.0, 4.0, 4.0))
	split.add_child(list_tray)

	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(_list_scroll)
	list_tray.add_child(_list_scroll)

	var list_pad := MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_right", 5)
	_list_scroll.add_child(list_pad)

	_list_box = VBoxContainer.new()
	_list_box.name = "ApricornRecipeList"
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 1)
	list_pad.add_child(_list_box)

	# Right Pane: Carved-Bronze Preview Workbench (~46% width)
	var preview_panel := PanelContainer.new()
	preview_panel.name = "WorkbenchPreviewPane"
	preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_panel.size_flags_stretch_ratio = 1.0
	preview_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 5.0, 6.0, 5.0))
	split.add_child(preview_panel)

	var pvb := VBoxContainer.new()
	pvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pvb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pvb.add_theme_constant_override("separation", 4)
	preview_panel.add_child(pvb)

	# Preview Header + Recessed Bronze Bezel
	var bezel_row := HBoxContainer.new()
	bezel_row.add_theme_constant_override("separation", 6)
	pvb.add_child(bezel_row)

	_preview_bezel = PanelContainer.new()
	_preview_bezel.name = "BallPreviewBezel"
	_preview_bezel.custom_minimum_size = Vector2(44.0, 44.0)
	_preview_bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_preview_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0))
	bezel_row.add_child(_preview_bezel)

	var bezel_stack := Control.new()
	bezel_stack.custom_minimum_size = Vector2(36.0, 36.0)
	_preview_bezel.add_child(bezel_stack)

	_preview_ball_tex = TextureRect.new()
	_preview_ball_tex.name = "PreviewBallSprite"
	_preview_ball_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_ball_tex.offset_left = 3.0
	_preview_ball_tex.offset_top = 3.0
	_preview_ball_tex.offset_right = -3.0
	_preview_ball_tex.offset_bottom = -3.0
	_preview_ball_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_ball_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_ball_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel_stack.add_child(_preview_ball_tex)

	_preview_sparkle_lbl = Label.new()
	_preview_sparkle_lbl.text = "✦"
	_preview_sparkle_lbl.position = Vector2(24.0, 0.0)
	_preview_sparkle_lbl.modulate.a = 0.0
	_style_lbl(_preview_sparkle_lbl, 8, Color("#FFF4A8"))
	bezel_stack.add_child(_preview_sparkle_lbl)

	var name_vb := VBoxContainer.new()
	name_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_vb.add_theme_constant_override("separation", 2)
	bezel_row.add_child(name_vb)

	var bp_tag := Label.new()
	bp_tag.text = "BLUEPRINT PREVIEW"
	_style_lbl(bp_tag, 5, MesozoicUIStyle.COL_AMBER_GOLD)
	name_vb.add_child(bp_tag)

	_preview_name_lbl = Label.new()
	_preview_name_lbl.text = "FAST BALL"
	_style_lbl(_preview_name_lbl, 8, Color("#FFF7DC"))
	name_vb.add_child(_preview_name_lbl)

	_preview_bag_lbl = Label.new()
	_preview_bag_lbl.text = "IN BAG: 0"
	_style_lbl(_preview_bag_lbl, 5, Color("#8CF0B8"))
	name_vb.add_child(_preview_bag_lbl)

	pvb.add_child(MesozoicUIStyle.make_beveled_bronze_divider())

	# Apricorn Ingredients & Fee Recessed Pill
	var ing_card := PanelContainer.new()
	ing_card.name = "IngredientsCard"
	ing_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ing_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 3.0, 5.0, 3.0))
	pvb.add_child(ing_card)

	var ing_vb := VBoxContainer.new()
	ing_vb.add_theme_constant_override("separation", 2)
	ing_card.add_child(ing_vb)

	var ing_hdr := Label.new()
	ing_hdr.text = "REQUIRED MATERIALS"
	_style_lbl(ing_hdr, 5, MesozoicUIStyle.COL_AMBER_GOLD)
	ing_vb.add_child(ing_hdr)

	var ing_row := HBoxContainer.new()
	ing_row.add_theme_constant_override("separation", 5)
	ing_vb.add_child(ing_row)

	_preview_apricorn_swatch = ColorRect.new()
	_preview_apricorn_swatch.custom_minimum_size = Vector2(8.0, 8.0)
	_preview_apricorn_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_preview_apricorn_swatch.color = Color("#FFFFFF")
	ing_row.add_child(_preview_apricorn_swatch)

	_preview_apricorn_lbl = Label.new()
	_preview_apricorn_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_apricorn_lbl.text = "WHITE APRICORN x1 (HAVE 0)"
	_style_lbl(_preview_apricorn_lbl, 5, Color("#FAF4E4"))
	ing_row.add_child(_preview_apricorn_lbl)

	_preview_fee_lbl = Label.new()
	_preview_fee_lbl.text = "FORGE FEE: ₽150"
	_style_lbl(_preview_fee_lbl, 5, Color("#FFD66B"))
	ing_vb.add_child(_preview_fee_lbl)

	# Catch-Rate Bonus Description Pill
	var desc_card := PanelContainer.new()
	desc_card.name = "CatchRateBonusCard"
	desc_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	desc_card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 3.0, 5.0, 3.0))
	pvb.add_child(desc_card)

	var desc_vb := VBoxContainer.new()
	desc_vb.add_theme_constant_override("separation", 2)
	desc_card.add_child(desc_vb)

	var desc_hdr := Label.new()
	desc_hdr.text = "CATCH-RATE BONUS"
	_style_lbl(desc_hdr, 5, Color("#8CE6FF"))
	desc_vb.add_child(desc_hdr)

	_preview_desc_lbl = Label.new()
	_preview_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_lbl(_preview_desc_lbl, 5, Color("#EAE1CE"))
	desc_vb.add_child(_preview_desc_lbl)

	# Bottom Workbench Actions: Buy Apricorn Supply + Tactile Crimson-Bronze CRAFT Button
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 4)
	pvb.add_child(act_row)

	_preview_buy_apri_btn = Button.new()
	_preview_buy_apri_btn.name = "BuyApricornSupplyBtn"
	_preview_buy_apri_btn.text = "BUY APRICORN · ₽150"
	_preview_buy_apri_btn.custom_minimum_size = Vector2(0.0, 20.0)
	_preview_buy_apri_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_buy_apri_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(_preview_buy_apri_btn, pixel_font, 5, false, false)
	_preview_buy_apri_btn.pressed.connect(_on_buy_apricorn_pressed)
	act_row.add_child(_preview_buy_apri_btn)

	_preview_craft_btn = Button.new()
	_preview_craft_btn.name = "CraftSelectedBallBtn"
	_preview_craft_btn.text = "CRAFT x1 · ₽150 [E]"
	_preview_craft_btn.custom_minimum_size = Vector2(0.0, 20.0)
	_preview_craft_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_craft_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(_preview_craft_btn, pixel_font, 6, false, true)
	_preview_craft_btn.pressed.connect(_on_craft_selected_pressed)
	act_row.add_child(_preview_craft_btn)

	# --- FOOTER FEEDBACK BAR ---
	var foot_bar := PanelContainer.new()
	foot_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	foot_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0))
	vb.add_child(foot_bar)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "[W/S] Blueprint  •  [A/D] Batch (x1/x3/x5)  •  [E/Enter] Craft  •  [ESC] Close"
	_style_lbl(_feedback_lbl, 5, MesozoicUIStyle.COL_MUTED_SAND)
	foot_bar.add_child(_feedback_lbl)


func _refresh_rows() -> void:
	if is_instance_valid(_wallet_lbl):
		_wallet_lbl.text = GameState.format_pokedollars(GameState.wallet)
	for i in range(_qty_btns.size()):
		MesozoicUIStyle.style_bronze_button(_qty_btns[i], pixel_font, 5, i == _craft_qty_idx, false)
	if not is_instance_valid(_list_box):
		return
	for ch in _list_box.get_children():
		_list_box.remove_child(ch)
		ch.queue_free()
	_displayed_ball_ids.clear()
	_recipes_cache.clear()
	_craft_btns.clear()
	_row_buttons.clear()

	var qty := get_active_craft_quantity()
	var ordered := OrbArtisan.get_ordered_apricorn_recipes()
	if not ordered.is_empty():
		_selected_row_idx = clampi(_selected_row_idx, 0, ordered.size() - 1)

	for ri in range(ordered.size()):
		var rec: Dictionary = ordered[ri] as Dictionary
		var bid: String = str(rec["ball_id"])
		var apri_id: String = str(rec["apricorn_id"])
		var apri_lbl: String = str(rec["apricorn_label"])
		var apri_meta: Dictionary = OrbArtisan.APRICORN_TYPES.get(apri_id, {}) as Dictionary
		var apri_col: Color = apri_meta.get("color", MesozoicUIStyle.COL_AMBER_GOLD) as Color
		var have_apri: int = int(GameState.bag.get(apri_id, 0))
		var owned_balls: int = int(GameState.bag.get(bid, 0))
		var can_craft: bool = bool(OrbArtisan.can_craft_orb(bid, qty).get("ok", false))
		var is_sel := (ri == _selected_row_idx)
		_displayed_ball_ids.append(bid)
		_recipes_cache.append(rec)

		var row_btn := Button.new()
		row_btn.name = "ApricornRecipeRow_%s" % bid
		row_btn.text = ""
		row_btn.custom_minimum_size = Vector2(0.0, 18.0)
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var row_key := "plaque_amber_selected" if is_sel else "plaque_slate_row"
		row_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(row_key, 5.0, 1.0, 5.0, 1.0))
		row_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if is_sel else "plaque_slate_hover", 5.0, 1.0, 5.0, 1.0))
		row_btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 5.0, 1.0, 5.0, 1.0))
		row_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 5.0, 1.0, 5.0, 1.0))
		var cap_ri := ri
		row_btn.pressed.connect(func() -> void: select_recipe_index(cap_ri))
		_list_box.add_child(row_btn)
		_row_buttons.append(row_btn)
		_craft_btns.append(_preview_craft_btn)

		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 5.0
		hb.offset_right = -10.0
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 4)
		row_btn.add_child(hb)

		var ptr := Label.new()
		ptr.text = "▸" if is_sel else " "
		ptr.custom_minimum_size = Vector2(6.0, 0.0)
		ptr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ptr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_lbl(ptr, 6, Color("#FFD970"))
		hb.add_child(ptr)

		var ball_ic := TextureRect.new()
		ball_ic.name = "CraftBallIcon_%s" % bid
		ball_ic.texture = PokeBallDatabase.get_ball_texture(bid, false, false)
		ball_ic.custom_minimum_size = Vector2(14.0, 14.0)
		ball_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ball_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ball_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ball_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ball_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ball_ic)

		var nm := Label.new()
		nm.text = PokeBallDatabase.get_display_name(bid).to_upper()
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.clip_text = true
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_lbl(nm, 6, Color("#FFF7DC") if is_sel else (MesozoicUIStyle.COL_CREAM_TEXT if can_craft else Color("#8E887C")))
		hb.add_child(nm)

		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(5.0, 5.0)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.color = apri_col
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(sw)

		var st := Label.new()
		st.text = "%d/%d" % [have_apri, qty]
		st.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_lbl(st, 5, Color("#8CF0B8") if have_apri >= qty else Color("#E8928C"))
		hb.add_child(st)

		var bg_c := Label.new()
		bg_c.text = "x%d" % owned_balls
		bg_c.custom_minimum_size = Vector2(18.0, 0.0)
		bg_c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bg_c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bg_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_lbl(bg_c, 5, Color("#C4BAA4"))
		hb.add_child(bg_c)

	_refresh_preview_pane()


func _refresh_preview_pane() -> void:
	if _recipes_cache.is_empty():
		return
	var idx := clampi(_selected_row_idx, 0, _recipes_cache.size() - 1)
	var rec: Dictionary = _recipes_cache[idx]
	var qty := get_active_craft_quantity()
	var bid: String = str(rec["ball_id"])
	var apri_id: String = str(rec["apricorn_id"])
	var apri_lbl: String = str(rec["apricorn_label"])
	var apri_meta: Dictionary = OrbArtisan.APRICORN_TYPES.get(apri_id, {}) as Dictionary
	var apri_col: Color = apri_meta.get("color", MesozoicUIStyle.COL_AMBER_GOLD) as Color
	var total_fee: int = int(rec.get("fee_gold", 150)) * qty
	var have_apri: int = int(GameState.bag.get(apri_id, 0))
	var owned_balls: int = int(GameState.bag.get(bid, 0))
	var can_craft: bool = bool(OrbArtisan.can_craft_orb(bid, qty).get("ok", false))

	if is_instance_valid(_preview_bezel):
		_preview_bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber" if can_craft else "portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0))
	if is_instance_valid(_preview_ball_tex):
		_preview_ball_tex.texture = PokeBallDatabase.get_ball_texture(bid, false, false)
	if is_instance_valid(_preview_name_lbl):
		_preview_name_lbl.text = PokeBallDatabase.get_display_name(bid).to_upper()
	if is_instance_valid(_preview_bag_lbl):
		_preview_bag_lbl.text = "IN BAG: %d" % owned_balls
	if is_instance_valid(_preview_apricorn_swatch):
		_preview_apricorn_swatch.color = apri_col
	if is_instance_valid(_preview_apricorn_lbl):
		_preview_apricorn_lbl.text = "%s x%d (HAVE: %d)" % [apri_lbl.to_upper(), qty, have_apri]
		_preview_apricorn_lbl.add_theme_color_override("font_color", Color("#98F4B8") if have_apri >= qty else Color("#F08A84"))
	if is_instance_valid(_preview_fee_lbl):
		var enough_gold := GameState.wallet >= total_fee
		_preview_fee_lbl.text = "FORGE FEE: %s" % GameState.format_pokedollars(total_fee)
		_preview_fee_lbl.add_theme_color_override("font_color", Color("#FFD66B") if enough_gold else Color("#F08A84"))
	if is_instance_valid(_preview_desc_lbl):
		_preview_desc_lbl.text = str(rec.get("description", "Specialty Apricorn Ball."))
	if is_instance_valid(_preview_buy_apri_btn):
		var apri_cost: int = 150 * qty
		_preview_buy_apri_btn.text = "BUY x%d · %s" % [qty, GameState.format_pokedollars(apri_cost)]
		_preview_buy_apri_btn.disabled = GameState.wallet < apri_cost
		MesozoicUIStyle.style_bronze_button(_preview_buy_apri_btn, pixel_font, 5, false, false)
	if is_instance_valid(_preview_craft_btn):
		_preview_craft_btn.text = "CRAFT x%d · %s [E]" % [qty, GameState.format_pokedollars(total_fee)]
		_preview_craft_btn.disabled = not can_craft
		MesozoicUIStyle.style_bronze_button(_preview_craft_btn, pixel_font, 6, false, true)


func _on_buy_apricorn_pressed() -> void:
	if _recipes_cache.is_empty():
		return
	var idx := clampi(_selected_row_idx, 0, _recipes_cache.size() - 1)
	var rec: Dictionary = _recipes_cache[idx]
	var qty := get_active_craft_quantity()
	var apri_id: String = str(rec["apricorn_id"])
	var apri_lbl: String = str(rec["apricorn_label"])
	var total_cost: int = 150 * qty
	if GameState.wallet < total_cost:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
		return
	GameState.wallet = maxi(0, GameState.wallet - total_cost)
	GameState.bag[apri_id] = int(GameState.bag.get(apri_id, 0)) + qty
	GameState.save_game()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.5)
	if is_instance_valid(_feedback_lbl):
		_feedback_lbl.text = "Bought %dx %s from Artisan Kurtis's grove basket! (Have: %d)" % [qty, apri_lbl, int(GameState.bag.get(apri_id, 0))]
		_feedback_lbl.add_theme_color_override("font_color", Color("#98F4B8"))
	_refresh_rows()


func _on_craft_selected_pressed() -> void:
	if _displayed_ball_ids.is_empty():
		return
	var idx := clampi(_selected_row_idx, 0, _displayed_ball_ids.size() - 1)
	_on_craft_pressed(_displayed_ball_ids[idx], get_active_craft_quantity())


func _on_craft_pressed(ball_id: String, qty: int = 1) -> void:
	var res := OrbArtisan.craft_custom_orb(ball_id, qty, true)
	if bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_cue("sfx_iron_clang", true, -2.0)
			AudioManager.play_cue("shiny_chime", false, -4.0)
			AudioManager.play_sfx("ui_confirm", 0.02, -2.5)
		_play_forge_sparkle_fx()
		if is_instance_valid(_feedback_lbl):
			_feedback_lbl.text = "✦ CLANG! Forged %dx %s! (In Bag: %d)" % [qty, PokeBallDatabase.get_display_name(ball_id), int(res.get("bag_total", qty))]
			_feedback_lbl.add_theme_color_override("font_color", Color("#98F4B8"))
		ball_crafted.emit(ball_id, qty)
		_refresh_rows()
	else:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
		if is_instance_valid(_feedback_lbl):
			_feedback_lbl.text = "Cannot craft %dx %s (%s)." % [qty, PokeBallDatabase.get_display_name(ball_id), str(res.get("reason", "missing materials"))]
			_feedback_lbl.add_theme_color_override("font_color", Color("#F0948E"))


func _play_forge_sparkle_fx() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_preview_ball_tex):
		_preview_ball_tex.modulate = Color(1.5, 1.35, 0.9, 1.0)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_preview_ball_tex, "modulate", Color.WHITE, 0.28).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(_preview_sparkle_lbl):
		_preview_sparkle_lbl.modulate.a = 1.0
		var stw := create_tween()
		stw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		stw.tween_property(_preview_sparkle_lbl, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.90))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
