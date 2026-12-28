class_name DeoxysFormModal
extends CanvasLayer

## Handcrafted Carved Aged-Bronze & Dark-Basalt Deoxys 4-Forme Selection Modal
## (res://ui/DeoxysFormModal.tscn / res://ui/deoxys_form_modal.gd).
## - Uses 100% real pixel-art 9-slice StyleBoxTexture assets from res://assets/ui/paleo_tech/
##   (frame_bronze_outer, header_bronze_bar, recessed_slate_pill, plaque_slate_row,
##   plaque_slate_hover, plaque_amber_selected, portrait_bezel_bronze, btn_crimson_bronze).
## - Zero flat StyleBoxFlat rectangles; strict TEXTURE_FILTER_NEAREST on all sprites & icons.
## - Shows live 6-stat bar diff preview (HP/ATK/DEF/SPA/SPD/SPE), preserves HP%, EVs, IVs,
##   moveset, and is_shiny across swaps, and plays a cosmic resonance chime + magenta-white
##   pixel starburst flash on confirm.

signal form_changed(party_index: int, old_form_id: String, new_form_id: String)
signal closed

const COL_GOLD_TITLE: Color = Color("#FFF2B8")
const COL_AMBER_ACCENT: Color = Color("#F4A236")
const COL_CREAM_TEXT: Color = Color("#F4ECD8")
const COL_MUTED_SLATE: Color = Color("#A8B0C2")
const COL_DIFF_POS: Color = Color("#5CE888")
const COL_DIFF_NEG: Color = Color("#FF6A6A")
const COL_DIFF_NEUT: Color = Color("#98A2B6")
const COL_COSMIC_MAG: Color = Color("#F862F0")
const COL_COSMIC_CYAN: Color = Color("#62ECFF")

const STAT_META: Array[Dictionary] = [
	{ "key": "hp",     "label": "HP",  "col": Color("#5EE482") },
	{ "key": "atk",    "label": "ATK", "col": Color("#FF725C") },
	{ "key": "def",    "label": "DEF", "col": Color("#F4B844") },
	{ "key": "sp_atk", "label": "SPA", "col": Color("#DC78FF") },
	{ "key": "sp_def", "label": "SPD", "col": Color("#64D4FF") },
	{ "key": "spd",    "label": "SPE", "col": Color("#FFE668") },
]

static var _pointer_tex_cache: ImageTexture = null
static var _star_flash_tex_cache: ImageTexture = null

var _party_index: int = -1
var _source_label: String = "WORLDHEARTH OBSERVATORY"
var _auto_save_on_swap: bool = true
var _selected_idx: int = 0
var _active_form_id: String = DeoxysFormDB.DEFAULT_FORM_ID
var _close_cb: Callable = Callable()

var _style_outer: StyleBoxTexture = null
var _style_header: StyleBoxTexture = null
var _style_pill: StyleBoxTexture = null
var _style_row_normal: StyleBoxTexture = null
var _style_row_hover: StyleBoxTexture = null
var _style_row_selected: StyleBoxTexture = null
var _style_bezel: StyleBoxTexture = null
var _style_btn_crimson: StyleBoxTexture = null
var _style_btn_crimson_focus: StyleBoxTexture = null

var _root_panel: PanelContainer = null
var _header_badge_lbl: Label = null
var _form_buttons: Array[Button] = []
var _row_arrows: Array[TextureRect] = []
var _row_active_pills: Array[Label] = []
var _preview_sprite: TextureRect = null
var _preview_stage: Control = null
var _preview_title_lbl: Label = null
var _preview_role_lbl: Label = null
var _preview_desc_lbl: Label = null
var _preview_perk_lbl: Label = null
var _stat_rows: Array[Dictionary] = []
var _status_lbl: Label = null
var _confirm_btn: Button = null
var _close_btn: Button = null
var _flash_overlay: ColorRect = null


func configure(
	p_party_index: int,
	p_source_label: String = "WORLDHEARTH OBSERVATORY",
	p_auto_save: bool = true,
	p_close_cb: Callable = Callable()
) -> void:
	_party_index = p_party_index
	_source_label = p_source_label.strip_edges().to_upper()
	_auto_save_on_swap = p_auto_save
	_close_cb = p_close_cb


func _ready() -> void:
	name = "DeoxysFormModal"
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	if _party_index < 0 and GameState != null:
		_party_index = GameState.find_party_deoxys_index()
	var mon := _get_deoxys_member()
	_active_form_id = DeoxysFormDB.get_member_form_id(mon) if not mon.is_empty() else DeoxysFormDB.DEFAULT_FORM_ID
	var init_i := DeoxysFormDB.FORM_ORDER.find(_active_form_id)
	_selected_idx = init_i if init_i >= 0 else 0
	_load_styles()
	_build_ui()
	_refresh_selection()
	_play_open_tween()


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)


func _get_deoxys_member() -> Dictionary:
	if GameState == null or _party_index < 0 or _party_index >= GameState.party.size():
		return {}
	return GameState.party[_party_index] as Dictionary


func _load_styles() -> void:
	_style_outer = MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 10.0, 12.0, 10.0)
	_style_header = MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 8.0, 3.0, 8.0, 3.0)
	_style_pill = MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0)
	_style_row_normal = MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 3.0, 6.0, 3.0)
	_style_row_hover = MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 6.0, 3.0, 6.0, 3.0)
	_style_row_selected = MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 3.0, 6.0, 3.0)
	_style_bezel = MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 6.0, 6.0, 6.0, 6.0)
	_style_btn_crimson = MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 10.0, 3.0, 10.0, 3.0)
	_style_btn_crimson_focus = MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 10.0, 3.0, 10.0, 3.0)


func _clone_pad(sb: StyleBoxTexture, l: float, t: float, r: float, b: float) -> StyleBoxTexture:
	var c := sb.duplicate() as StyleBoxTexture
	c.content_margin_left = l
	c.content_margin_top = t
	c.content_margin_right = r
	c.content_margin_bottom = b
	return c


static func _get_pointer_tex() -> ImageTexture:
	if _pointer_tex_cache != null:
		return _pointer_tex_cache
	var img := Image.create(6, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#2B1A08")
	var gold := Color("#FFE26A")
	var hi := Color("#FFF9CC")
	var rows: Array[String] = [
		"oo....",
		"oHo...",
		"oHGo..",
		"oHGGo.",
		"oHGo..",
		"oHo...",
		"oo....",
	]
	for y in range(7):
		for x in range(6):
			match rows[y][x]:
				"o": img.set_pixel(x, y, outline)
				"G": img.set_pixel(x, y, gold)
				"H": img.set_pixel(x, y, hi)
	_pointer_tex_cache = ImageTexture.create_from_image(img)
	return _pointer_tex_cache


static func _get_star_flash_tex() -> ImageTexture:
	if _star_flash_tex_cache != null:
		return _star_flash_tex_cache
	var sz := 33
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := 16
	for y in range(sz):
		for x in range(sz):
			var dx := absi(x - c)
			var dy := absi(y - c)
			var on_axis := (dx <= 1 and dy <= 15) or (dy <= 1 and dx <= 15)
			var on_diag := (absi(dx - dy) <= 1 and dx <= 10)
			var d := sqrt(float(dx * dx + dy * dy))
			if d <= 3.2:
				img.set_pixel(x, y, Color("#FFFFFF"))
			elif on_axis:
				var col := Color("#FFF2FF") if d <= 8.0 else Color("#FF66F4")
				img.set_pixel(x, y, col)
			elif on_diag:
				var col2 := Color("#98F4FF") if d <= 6.5 else Color("#D84CF0")
				img.set_pixel(x, y, col2)
	_star_flash_tex_cache = ImageTexture.create_from_image(img)
	return _star_flash_tex_cache


func _apply_font(ctrl: Control, sz: int, col: Color) -> void:
	var pfont := MesozoicUIStyle.get_pixel_font()
	if pfont != null:
		ctrl.add_theme_font_override("font", pfont)
	ctrl.add_theme_font_size_override("font_size", sz)
	ctrl.add_theme_color_override("font_color", col)


func _make_lbl(txt: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_font(l, sz, col)
	return l


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "ModalDimBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.03, 0.05, 0.62)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(center)

	_root_panel = PanelContainer.new()
	_root_panel.name = "DeoxysFormOuterFrame"
	_root_panel.custom_minimum_size = Vector2(354.0, 212.0)
	_root_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root_panel.add_theme_stylebox_override("panel", _clone_pad(_style_outer, 10.0, 8.0, 10.0, 8.0))
	center.add_child(_root_panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 5)
	_root_panel.add_child(main_vb)

	# 1. Carved-Bronze Header Bar
	var hdr_panel := PanelContainer.new()
	hdr_panel.name = "HeaderBar"
	hdr_panel.add_theme_stylebox_override("panel", _clone_pad(_style_header, 7.0, 3.0, 7.0, 3.0))
	main_vb.add_child(hdr_panel)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 5)
	hdr_panel.add_child(hdr_hb)

	var met_icon := TextureRect.new()
	met_icon.name = "MeteoriteHeaderIcon"
	met_icon.custom_minimum_size = Vector2(14.0, 14.0)
	met_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	met_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	met_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	met_icon.texture = HD2DMenuIcons.get_item_preview_icon("cosmic_meteorite", "KEY ITEM", COL_COSMIC_MAG)
	hdr_hb.add_child(met_icon)

	var title_lbl := _make_lbl("DEOXYS FORME RESONANCE", 7, COL_GOLD_TITLE)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_hb.add_child(title_lbl)

	var badge_pill := PanelContainer.new()
	badge_pill.add_theme_stylebox_override("panel", _clone_pad(_style_pill, 6.0, 1.0, 6.0, 1.0))
	hdr_hb.add_child(badge_pill)
	_header_badge_lbl = _make_lbl("", 6, COL_AMBER_ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	badge_pill.add_child(_header_badge_lbl)

	# 2. Body Split: Left Forme List (4 Beveled Plaques) | Right Preview & Live Stat Diffs
	var body_hb := HBoxContainer.new()
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 7)
	main_vb.add_child(body_hb)

	# LEFT COLUMN — 4 Selectable Forme Plaques
	var left_vb := VBoxContainer.new()
	left_vb.custom_minimum_size = Vector2(138.0, 0.0)
	left_vb.add_theme_constant_override("separation", 4)
	body_hb.add_child(left_vb)

	var mon := _get_deoxys_member()
	var is_sh := bool(mon.get("is_shiny", false))
	_form_buttons.clear()
	_row_arrows.clear()
	_row_active_pills.clear()

	for i in range(DeoxysFormDB.FORM_ORDER.size()):
		var fid := DeoxysFormDB.FORM_ORDER[i]
		var fd := DeoxysFormDB.get_form_data(fid)

		var row_wrap := HBoxContainer.new()
		row_wrap.add_theme_constant_override("separation", 2)
		left_vb.add_child(row_wrap)

		var arrow := TextureRect.new()
		arrow.custom_minimum_size = Vector2(6.0, 7.0)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		arrow.texture = _get_pointer_tex()
		arrow.modulate.a = 0.0
		row_wrap.add_child(arrow)
		_row_arrows.append(arrow)

		var btn := Button.new()
		btn.name = "FormBtn_%s" % fid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(126.0, 31.0)
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.focus_mode = Control.FOCUS_ALL
		btn.add_theme_stylebox_override("normal", _clone_pad(_style_row_normal, 5.0, 2.0, 5.0, 2.0))
		btn.add_theme_stylebox_override("hover", _clone_pad(_style_row_hover, 5.0, 2.0, 5.0, 2.0))
		btn.add_theme_stylebox_override("focus", _clone_pad(_style_row_selected, 5.0, 2.0, 5.0, 2.0))
		btn.add_theme_stylebox_override("pressed", _clone_pad(_style_row_selected, 5.0, 2.0, 5.0, 2.0))
		row_wrap.add_child(btn)

		var inner_hb := HBoxContainer.new()
		inner_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner_hb.offset_left = 5.0
		inner_hb.offset_right = -5.0
		inner_hb.offset_top = 2.0
		inner_hb.offset_bottom = -2.0
		inner_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_hb.add_theme_constant_override("separation", 5)
		btn.add_child(inner_hb)

		var mini_sp := TextureRect.new()
		mini_sp.custom_minimum_size = Vector2(22.0, 22.0)
		mini_sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mini_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mini_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mini_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mini_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		FusionSpriteBuilder.apply_creature_visual(mini_sp, {
			"species_id": "deoxys",
			"current_form_id": fid,
			"deoxys_form": fid,
			"is_shiny": is_sh,
		})
		inner_hb.add_child(mini_sp)

		var txt_vb := VBoxContainer.new()
		txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		txt_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_vb.add_theme_constant_override("separation", 0)
		inner_hb.add_child(txt_vb)

		var name_hb := HBoxContainer.new()
		name_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_hb.add_theme_constant_override("separation", 3)
		txt_vb.add_child(name_hb)

		var fn_lbl := _make_lbl(str(fd.get("short_name", "Normal")).to_upper(), 7, COL_GOLD_TITLE)
		fn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fn_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_hb.add_child(fn_lbl)

		var act_lbl := _make_lbl("ACTIVE", 5, COL_DIFF_POS, HORIZONTAL_ALIGNMENT_RIGHT)
		act_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		act_lbl.visible = false
		name_hb.add_child(act_lbl)
		_row_active_pills.append(act_lbl)

		var acc_c := Color(str(fd.get("accent_color", "#F4A236")))
		var role_short := str(fd.get("role_tag", "BALANCED")).split("&")[0].strip_edges()
		var sub_lbl := _make_lbl(role_short, 5, acc_c.lightened(0.22))
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_vb.add_child(sub_lbl)

		var cap_i := i
		btn.focus_entered.connect(func() -> void: _on_row_focused(cap_i))
		btn.mouse_entered.connect(func() -> void:
			btn.grab_focus()
			_on_row_focused(cap_i)
		)
		btn.pressed.connect(func() -> void:
			_selected_idx = cap_i
			_refresh_selection()
			_confirm_form_swap()
		)
		_form_buttons.append(btn)

	# RIGHT COLUMN — Beveled Sprite Stage + Live 6-Stat Bar Diff Preview
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 4)
	body_hb.add_child(right_vb)

	# Top Hero Card: Sprite Bezel + Role Summary
	var hero_hb := HBoxContainer.new()
	hero_hb.add_theme_constant_override("separation", 6)
	right_vb.add_child(hero_hb)

	var bezel := PanelContainer.new()
	bezel.name = "DeoxysPreviewBezel"
	bezel.custom_minimum_size = Vector2(62.0, 62.0)
	bezel.add_theme_stylebox_override("panel", _clone_pad(_style_bezel, 4.0, 4.0, 4.0, 4.0))
	hero_hb.add_child(bezel)

	_preview_stage = Control.new()
	_preview_stage.name = "PreviewSpriteStage"
	_preview_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.add_child(_preview_stage)

	_preview_sprite = TextureRect.new()
	_preview_sprite.name = "DeoxysPreviewSprite"
	_preview_sprite.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_stage.add_child(_preview_sprite)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vb.add_theme_constant_override("separation", 2)
	hero_hb.add_child(info_vb)

	_preview_title_lbl = _make_lbl("NORMAL FORME", 7, COL_GOLD_TITLE)
	info_vb.add_child(_preview_title_lbl)

	_preview_role_lbl = _make_lbl("BALANCED OFFENSE & SPEED", 5, COL_COSMIC_CYAN)
	info_vb.add_child(_preview_role_lbl)

	_preview_desc_lbl = _make_lbl("", 5, COL_CREAM_TEXT)
	_preview_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_desc_lbl.custom_minimum_size = Vector2(114.0, 22.0)
	info_vb.add_child(_preview_desc_lbl)

	_preview_perk_lbl = _make_lbl("", 5, COL_AMBER_ACCENT)
	info_vb.add_child(_preview_perk_lbl)

	# Recessed Live 6-Stat Bar Diff Panel
	var stats_panel := PanelContainer.new()
	stats_panel.name = "StatDiffPanel"
	stats_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_panel.add_theme_stylebox_override("panel", _clone_pad(_style_pill, 6.0, 4.0, 6.0, 4.0))
	right_vb.add_child(stats_panel)

	var stats_vb := VBoxContainer.new()
	stats_vb.add_theme_constant_override("separation", 2)
	stats_panel.add_child(stats_vb)

	_stat_rows.clear()
	for sm in STAT_META:
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 4)
		stats_vb.add_child(srow)

		var k_lbl := _make_lbl(str(sm["label"]), 5, sm["col"] as Color)
		k_lbl.custom_minimum_size = Vector2(19.0, 9.0)
		srow.add_child(k_lbl)

		var bar_bg := ColorRect.new()
		bar_bg.custom_minimum_size = Vector2(96.0, 6.0)
		bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar_bg.color = Color(0.08, 0.09, 0.12, 0.96)
		srow.add_child(bar_bg)

		var base_fill := ColorRect.new()
		base_fill.anchor_top = 0.0
		base_fill.anchor_bottom = 1.0
		base_fill.anchor_left = 0.0
		base_fill.anchor_right = 0.5
		base_fill.color = sm["col"] as Color
		bar_bg.add_child(base_fill)

		var delta_fill := ColorRect.new()
		delta_fill.anchor_top = 0.0
		delta_fill.anchor_bottom = 1.0
		delta_fill.anchor_left = 0.5
		delta_fill.anchor_right = 0.5
		delta_fill.color = COL_DIFF_POS
		bar_bg.add_child(delta_fill)

		var val_lbl := _make_lbl("150", 5, COL_CREAM_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		val_lbl.custom_minimum_size = Vector2(21.0, 9.0)
		srow.add_child(val_lbl)

		var diff_lbl := _make_lbl("—", 5, COL_DIFF_NEUT, HORIZONTAL_ALIGNMENT_RIGHT)
		diff_lbl.custom_minimum_size = Vector2(24.0, 9.0)
		srow.add_child(diff_lbl)

		_stat_rows.append({
			"key": str(sm["key"]),
			"base_fill": base_fill,
			"delta_fill": delta_fill,
			"val_lbl": val_lbl,
			"diff_lbl": diff_lbl,
		})

	# 3. Bottom Status Strip & Carved Action Buttons
	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 5)
	main_vb.add_child(foot_hb)

	var st_pill := PanelContainer.new()
	st_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_pill.add_theme_stylebox_override("panel", _clone_pad(_style_pill, 6.0, 2.0, 6.0, 2.0))
	foot_hb.add_child(st_pill)

	_status_lbl = _make_lbl("HP%, EVs, IVs & Shiny status are preserved.", 5, COL_CREAM_TEXT)
	st_pill.add_child(_status_lbl)

	_confirm_btn = Button.new()
	_confirm_btn.name = "ShiftFormConfirmBtn"
	_confirm_btn.text = "[E] SHIFT FORME"
	_confirm_btn.custom_minimum_size = Vector2(78.0, 17.0)
	_confirm_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_font(_confirm_btn, 6, COL_GOLD_TITLE)
	_confirm_btn.add_theme_stylebox_override("normal", _clone_pad(_style_row_selected, 6.0, 2.0, 6.0, 2.0))
	_confirm_btn.add_theme_stylebox_override("hover", _clone_pad(_style_row_selected, 6.0, 2.0, 6.0, 2.0))
	_confirm_btn.add_theme_stylebox_override("focus", _clone_pad(_style_row_selected, 6.0, 2.0, 6.0, 2.0))
	_confirm_btn.add_theme_stylebox_override("pressed", _clone_pad(_style_row_hover, 6.0, 2.0, 6.0, 2.0))
	_confirm_btn.add_theme_stylebox_override("disabled", _clone_pad(_style_row_normal, 6.0, 2.0, 6.0, 2.0))
	_confirm_btn.add_theme_color_override("font_disabled_color", COL_MUTED_SLATE)
	_confirm_btn.pressed.connect(_confirm_form_swap)
	foot_hb.add_child(_confirm_btn)

	_close_btn = Button.new()
	_close_btn.name = "CloseModalBtn"
	_close_btn.text = "CLOSE [ESC]"
	_close_btn.custom_minimum_size = Vector2(64.0, 17.0)
	_close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_font(_close_btn, 6, Color("#FFE2DC"))
	_close_btn.add_theme_stylebox_override("normal", _clone_pad(_style_btn_crimson, 6.0, 2.0, 6.0, 2.0))
	_close_btn.add_theme_stylebox_override("hover", _clone_pad(_style_btn_crimson_focus, 6.0, 2.0, 6.0, 2.0))
	_close_btn.add_theme_stylebox_override("focus", _clone_pad(_style_btn_crimson_focus, 6.0, 2.0, 6.0, 2.0))
	_close_btn.add_theme_stylebox_override("pressed", _clone_pad(_style_btn_crimson, 6.0, 2.0, 6.0, 2.0))
	_close_btn.pressed.connect(close_modal)
	foot_hb.add_child(_close_btn)

	# Magenta-White Cosmic Flash Overlay (for form swap confirmation!)
	_flash_overlay = ColorRect.new()
	_flash_overlay.name = "CosmicResonanceFlash"
	_flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_overlay.color = Color(1.0, 0.56, 0.96, 0.0)
	_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_overlay)

	call_deferred("_grab_selected_focus")


func _grab_selected_focus() -> void:
	if _selected_idx >= 0 and _selected_idx < _form_buttons.size() and is_instance_valid(_form_buttons[_selected_idx]):
		_form_buttons[_selected_idx].grab_focus()


func _on_row_focused(idx: int) -> void:
	if idx < 0 or idx >= DeoxysFormDB.FORM_ORDER.size():
		return
	if _selected_idx != idx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.04, -5.0)
	_selected_idx = idx
	_refresh_selection()


func _refresh_selection() -> void:
	var mon := _get_deoxys_member()
	var is_sh := bool(mon.get("is_shiny", false))
	var lv := int(mon.get("level", 70))
	_active_form_id = DeoxysFormDB.get_member_form_id(mon) if not mon.is_empty() else DeoxysFormDB.DEFAULT_FORM_ID
	if is_instance_valid(_header_badge_lbl):
		var sh_tag := "  ✦ SHINY" if is_sh else ""
		_header_badge_lbl.text = "LV.%d%s" % [lv, sh_tag]
		_header_badge_lbl.add_theme_color_override("font_color", ShinyVisuals.SHINY_GOLD_COLOR if is_sh else COL_AMBER_ACCENT)

	var target_fid := DeoxysFormDB.FORM_ORDER[clampi(_selected_idx, 0, DeoxysFormDB.FORM_ORDER.size() - 1)]
	var fd := DeoxysFormDB.get_form_data(target_fid)

	for i in range(_form_buttons.size()):
		var fid := DeoxysFormDB.FORM_ORDER[i]
		var is_sel := (i == _selected_idx)
		var is_act := (fid == _active_form_id)
		_row_arrows[i].modulate.a = 1.0 if is_sel else 0.0
		_row_active_pills[i].visible = is_act
		_form_buttons[i].add_theme_stylebox_override(
			"normal",
			_clone_pad(_style_row_selected if is_sel else _style_row_normal, 5.0, 2.0, 5.0, 2.0)
		)

	# Update nearest-neighbor preview sprite (strictly preserving dedicated Shiny sprites & shader!)
	if is_instance_valid(_preview_sprite):
		FusionSpriteBuilder.apply_creature_visual(_preview_sprite, {
			"species_id": "deoxys",
			"current_form_id": target_fid,
			"deoxys_form": target_fid,
			"is_shiny": is_sh,
		})
		_preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if is_instance_valid(_preview_title_lbl):
		_preview_title_lbl.text = str(fd.get("form_label", "Normal Forme")).to_upper()
	if is_instance_valid(_preview_role_lbl):
		_preview_role_lbl.text = str(fd.get("role_tag", ""))
		_preview_role_lbl.add_theme_color_override("font_color", Color(str(fd.get("accent_color", "#F4A236"))).lightened(0.24))
	if is_instance_valid(_preview_desc_lbl):
		_preview_desc_lbl.text = str(fd.get("description", ""))
	if is_instance_valid(_preview_perk_lbl):
		var cd_pct := int(roundf((1.0 - float(fd.get("cooldown_scale", 1.0))) * 100.0))
		var spd_pct := int(roundf((float(fd.get("move_speed_scale", 1.0)) - 1.0) * 100.0))
		var perk_s := "BASE BST 600"
		if cd_pct != 0 or spd_pct != 0:
			var cd_str := ("%+d%% CD" % [-cd_pct]) if cd_pct != 0 else ""
			var mv_str := ("%+d%% MOVE" % [spd_pct]) if spd_pct != 0 else ""
			perk_s = "BST 600  ·  %s %s" % [cd_str, mv_str]
		_preview_perk_lbl.text = perk_s.strip_edges()

	# Live 6-Stat Bar Diff Preview (comparing current active stats vs target form stats!)
	var cur_stats := DeoxysFormDB.preview_stats_for_form(mon, _active_form_id, GameState) if not mon.is_empty() else { "hp": 50, "atk": 150, "def": 50, "sp_atk": 150, "sp_def": 50, "spd": 150 }
	var tgt_stats := DeoxysFormDB.preview_stats_for_form(mon, target_fid, GameState) if not mon.is_empty() else DeoxysFormDB.get_form_base_stats(target_fid)
	var cur_base := DeoxysFormDB.get_form_base_stats(_active_form_id)
	var tgt_base := DeoxysFormDB.get_form_base_stats(target_fid)

	for sr in _stat_rows:
		var k := str(sr["key"])
		var cur_v := int(cur_stats.get(k, 50))
		var tgt_v := int(tgt_stats.get(k, 50))
		var diff := tgt_v - cur_v
		var cur_ratio := clampf(float(int(cur_base.get(k, 50))) / 185.0, 0.04, 1.0)
		var tgt_ratio := clampf(float(int(tgt_base.get(k, 50))) / 185.0, 0.04, 1.0)
		var base_f := sr["base_fill"] as ColorRect
		var delta_f := sr["delta_fill"] as ColorRect
		if tgt_ratio >= cur_ratio:
			base_f.anchor_left = 0.0
			base_f.anchor_right = cur_ratio
			delta_f.anchor_left = cur_ratio
			delta_f.anchor_right = tgt_ratio
			delta_f.color = COL_DIFF_POS
			delta_f.visible = (tgt_ratio > cur_ratio + 0.001)
		else:
			base_f.anchor_left = 0.0
			base_f.anchor_right = tgt_ratio
			delta_f.anchor_left = tgt_ratio
			delta_f.anchor_right = cur_ratio
			delta_f.color = COL_DIFF_NEG
			delta_f.visible = true
		(sr["val_lbl"] as Label).text = str(tgt_v)
		var dl := sr["diff_lbl"] as Label
		if diff > 0:
			dl.text = "+%d" % diff
			dl.add_theme_color_override("font_color", COL_DIFF_POS)
		elif diff < 0:
			dl.text = "%d" % diff
			dl.add_theme_color_override("font_color", COL_DIFF_NEG)
		else:
			dl.text = "—"
			dl.add_theme_color_override("font_color", COL_DIFF_NEUT)

	if is_instance_valid(_confirm_btn):
		var same := (target_fid == _active_form_id)
		_confirm_btn.text = "ACTIVE FORME" if same else "[E] SHIFT FORME"
		_confirm_btn.disabled = same


func select_form_index(idx: int) -> void:
	_selected_idx = clampi(idx, 0, DeoxysFormDB.FORM_ORDER.size() - 1)
	if _selected_idx >= 0 and _selected_idx < _form_buttons.size() and is_instance_valid(_form_buttons[_selected_idx]):
		_form_buttons[_selected_idx].grab_focus()
	_refresh_selection()


func _confirm_form_swap() -> void:
	if GameState == null or _party_index < 0:
		return
	var target_fid := DeoxysFormDB.FORM_ORDER[clampi(_selected_idx, 0, DeoxysFormDB.FORM_ORDER.size() - 1)]
	if target_fid == _active_form_id:
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "Deoxys is already resonating in %s!" % str(DeoxysFormDB.get_form_data(target_fid).get("form_label", "Normal Forme"))
		return
	var res := GameState.swap_deoxys_form(_party_index, target_fid, _auto_save_on_swap)
	if not bool(res.get("ok", false)):
		return
	var old_fid := str(res.get("old_form_id", _active_form_id))
	var new_fid := str(res.get("new_form_id", target_fid))
	_active_form_id = new_fid
	_refresh_selection()
	_play_cosmic_resonance_vfx()
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "Resonance complete! Shifted to %s!" % str(res.get("form_label", new_fid))
		_status_lbl.add_theme_color_override("font_color", COL_DIFF_POS)
	form_changed.emit(_party_index, old_fid, new_fid)


func _play_cosmic_resonance_vfx() -> void:
	## Plays crisp cosmic resonance chime SFX + brief magenta-white pixel starburst flash!
	if AudioManager != null:
		AudioManager.play_sfx("sfx_relic_pedestal", 0.08, -1.0)
		AudioManager.play_sfx("shiny_chime", 0.04, -2.5)
		AudioManager.play_cry("deoxys")

	if is_instance_valid(_flash_overlay):
		_flash_overlay.color = Color(1.0, 0.78, 0.98, 0.68)
		var ftw := create_tween()
		ftw.tween_property(_flash_overlay, "color", Color(0.96, 0.36, 0.94, 0.0), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if is_instance_valid(_preview_stage):
		var star := TextureRect.new()
		star.name = "CosmicResonanceStarburst"
		star.texture = _get_star_flash_tex()
		star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.set_anchors_preset(Control.PRESET_FULL_RECT)
		star.pivot_offset = _preview_stage.size * 0.5
		star.scale = Vector2(0.35, 0.35)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_preview_stage.add_child(star)
		var stw := star.create_tween()
		stw.set_parallel(true)
		stw.tween_property(star, "scale", Vector2(1.45, 1.45), 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		stw.tween_property(star, "modulate:a", 0.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		stw.chain().tween_callback(func() -> void:
			if is_instance_valid(star):
				star.queue_free()
		)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_modal()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_W or kc == KEY_UP:
			get_viewport().set_input_as_handled()
			var nxt := posmod(_selected_idx - 1, DeoxysFormDB.FORM_ORDER.size())
			_form_buttons[nxt].grab_focus()
			_on_row_focused(nxt)
		elif kc == KEY_S or kc == KEY_DOWN:
			get_viewport().set_input_as_handled()
			var nxt := posmod(_selected_idx + 1, DeoxysFormDB.FORM_ORDER.size())
			_form_buttons[nxt].grab_focus()
			_on_row_focused(nxt)
		elif kc == KEY_E or kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE:
			get_viewport().set_input_as_handled()
			_confirm_form_swap()


func _play_open_tween() -> void:
	if is_instance_valid(_root_panel):
		_root_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_root_panel, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func close_modal() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -3.5)
	closed.emit()
	if _close_cb.is_valid():
		_close_cb.call()
	queue_free()
