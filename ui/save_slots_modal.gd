class_name SaveSlotsModal
extends CanvasLayer

## Pokémon Infinite Fusion-Style 4-Slot Save Manager & New Game+ Wizard
## (res://ui/save_slots_modal.gd).
##
## Strictly 100% Carved-Bronze & Dark-Basalt 9-slice StyleBoxTexture (0 StyleBoxFlat)
## with TEXTURE_FILTER_NEAREST pixel typography and sprites.
##
## Modes:
##   - "title_manage"    : Title Screen 4-slot file browser (Continue / New Game / New Game+ / Copy / Delete)
##   - "pause_save_load" : In-Game Pause Menu Save & Load browser (Save to any slot / Load any slot / Delete)
##   - "ng_plus_setup"   : Direct New Game+ carry-over configuration wizard

signal closed
signal load_slot_requested(slot_index: int)
signal new_game_slot_requested(slot_index: int, overwrite_existing: bool)
signal ng_plus_confirmed(source_slot: int, target_slot: int, options: Dictionary)
signal slot_saved(slot_index: int)
signal slot_changed(slot_index: int)

const VIEW_W: float = 384.0
const VIEW_H: float = 240.0

var mode: String = "title_manage" # "title_manage" | "pause_save_load" | "ng_plus_setup"
var selected_slot: int = 0

# NG+ Wizard state
var _ng_source_slot: int = 0
var _ng_target_slot: int = 0
var _ng_carry_pokemon: bool = true
var _ng_carry_dex: bool = true
var _ng_carry_unlocks: bool = true
var _ng_scaled_challenge: bool = false
var _ng_eligible_slots: Array[int] = []

var _confirm_kind: String = "" # "" | "delete" | "overwrite_save" | "overwrite_ng"
var _confirm_target_slot: int = 0

var _root: Control = null
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _slots_view: VBoxContainer = null
var _ng_view: VBoxContainer = null
var _slot_cards: Array[PanelContainer] = []
var _action_row: HBoxContainer = null
var _status_lbl: Label = null
var _confirm_overlay: Control = null
var _confirm_title_lbl: Label = null
var _confirm_body_lbl: Label = null
var _confirm_ok_btn: Button = null
var _confirm_cancel_btn: Button = null

var _ng_src_lbl: Label = null
var _ng_dst_lbl: Label = null
var _ng_summary_lbl: Label = null
var _ng_opt_btns: Dictionary = {}

var _title_font: Font = null
var _body_font: Font = null


func configure(p_mode: String, p_initial_slot: int = -1) -> void:
	mode = p_mode.strip_edges().to_lower()
	if p_initial_slot >= 0:
		selected_slot = clampi(p_initial_slot, 0, GameState.SAVE_SLOT_COUNT - 1)
	elif GameState != null:
		selected_slot = clampi(GameState.active_save_slot, 0, GameState.SAVE_SLOT_COUNT - 1)


func _ready() -> void:
	name = "SaveSlotsModal"
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	_title_font = MesozoicUIStyle.get_title_font()
	_body_font = MesozoicUIStyle.get_pixel_font()
	_refresh_ng_defaults()
	_build_ui()
	if mode == "ng_plus_setup":
		_show_ng_wizard()
	else:
		_show_slots_list()


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)


func _refresh_ng_defaults() -> void:
	_ng_eligible_slots = GameState.get_ng_plus_eligible_slots() if GameState != null else []
	if not _ng_eligible_slots.is_empty():
		if selected_slot in _ng_eligible_slots:
			_ng_source_slot = selected_slot
		elif not _ng_eligible_slots.has(_ng_source_slot):
			_ng_source_slot = _ng_eligible_slots[0]
		# Prefer currently selected slot if empty, else first empty slot so original post-game save stays intact!
		if selected_slot >= 0 and not GameState.has_save_file(GameState.get_save_slot_path(selected_slot)):
			_ng_target_slot = selected_slot
		else:
			_ng_target_slot = _ng_source_slot
			for i in range(GameState.SAVE_SLOT_COUNT):
				if not GameState.has_save_file(GameState.get_save_slot_path(i)):
					_ng_target_slot = i
					break


func _sb(stem: String, ph: float = 6.0, pv: float = 3.0) -> StyleBoxTexture:
	return MesozoicUIStyle.load_paleo_tech_stylebox(stem, ph, pv, ph, pv)


func _style_lbl(lbl: Label, sz: int, col: Color, use_title: bool = false) -> void:
	var f: Font = _title_font if (use_title and _title_font != null) else _body_font
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.92))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _make_btn(text: String, variant: String = "slate", min_w: float = 54.0, font_sz: int = 6) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 16.0)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.focus_mode = Control.FOCUS_NONE
	var f: Font = _title_font if _title_font != null else _body_font
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color("#FFF6DE") if variant != "slate" else MesozoicUIStyle.COL_CREAM_TEXT)
	b.add_theme_color_override("font_hover_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	b.add_theme_color_override("font_disabled_color", Color("#6B645A"))
	match variant:
		"amber":
			b.add_theme_stylebox_override("normal", _sb("plaque_amber_selected", 9.0, 2.5))
			b.add_theme_stylebox_override("hover", _sb("header_bronze_bar", 9.0, 2.5))
			b.add_theme_stylebox_override("pressed", _sb("header_bronze_bar", 9.0, 2.5))
			b.add_theme_stylebox_override("disabled", _sb("recessed_slate_pill", 9.0, 2.5))
		"crimson":
			b.add_theme_stylebox_override("normal", _sb("btn_crimson_bronze", 9.0, 2.5))
			b.add_theme_stylebox_override("hover", _sb("btn_crimson_bronze_focus", 9.0, 2.5))
			b.add_theme_stylebox_override("pressed", _sb("btn_crimson_bronze_focus", 9.0, 2.5))
			b.add_theme_stylebox_override("disabled", _sb("recessed_slate_pill", 9.0, 2.5))
		_:
			b.add_theme_stylebox_override("normal", _sb("plaque_slate_row", 8.0, 2.5))
			b.add_theme_stylebox_override("hover", _sb("plaque_slate_hover", 8.0, 2.5))
			b.add_theme_stylebox_override("pressed", _sb("plaque_amber_selected", 8.0, 2.5))
			b.add_theme_stylebox_override("disabled", _sb("recessed_slate_pill", 8.0, 2.5))
	return b


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "SaveSlotsModalRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	MesozoicUIStyle.attach_modal_scrim(_root, self, 0.76)

	var frame := PanelContainer.new()
	frame.name = "SaveSlotsOuterFrame"
	frame.position = Vector2(10.0, 8.0)
	frame.size = Vector2(364.0, 224.0)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", _sb("frame_bronze_outer", 10.0, 8.0))
	_root.add_child(frame)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 4)
	frame.add_child(main_vb)

	# 1. Header Bar
	var hdr_bar := PanelContainer.new()
	hdr_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr_bar.add_theme_stylebox_override("panel", _sb("header_bronze_bar", 9.0, 2.5))
	main_vb.add_child(hdr_bar)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 6)
	hdr_bar.add_child(hdr_hb)

	_title_lbl = Label.new()
	_title_lbl.name = "SaveSlotsHeaderTitle"
	_title_lbl.text = "SAVE FILES & NEW GAME+"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(_title_lbl, 8, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	hdr_hb.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.name = "SaveSlotsHeaderSub"
	_sub_lbl.text = "4 INDEPENDENT SLOTS"
	_style_lbl(_sub_lbl, 5, Color("#E4D8BC"), false)
	hdr_hb.add_child(_sub_lbl)

	var close_btn := _make_btn("CLOSE [ESC]", "crimson", 58.0, 5)
	close_btn.custom_minimum_size = Vector2(58.0, 14.0)
	close_btn.pressed.connect(close_modal)
	hdr_hb.add_child(close_btn)

	# 2. Slots List View (4 Carved-Bronze Save File Cards)
	_slots_view = VBoxContainer.new()
	_slots_view.name = "SaveSlotsListView"
	_slots_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_view.add_theme_constant_override("separation", 3)
	main_vb.add_child(_slots_view)

	# 3. NG+ Setup Wizard View (hidden unless in NG+ mode)
	_ng_view = VBoxContainer.new()
	_ng_view.name = "NewGamePlusWizardView"
	_ng_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ng_view.add_theme_constant_override("separation", 4)
	_ng_view.visible = false
	main_vb.add_child(_ng_view)
	_build_ng_wizard_contents()

	# 4. Status Hint Line
	_status_lbl = Label.new()
	_status_lbl.name = "SaveSlotsStatusLabel"
	_status_lbl.text = "[W/S] Select Slot  •  [E/Enter] Confirm  •  [ESC] Close"
	_status_lbl.clip_text = true
	_style_lbl(_status_lbl, 5, Color("#E8CA82"), false)
	main_vb.add_child(_status_lbl)

	# 5. Bottom Action Row
	_action_row = HBoxContainer.new()
	_action_row.name = "SaveSlotsActionRow"
	_action_row.add_theme_constant_override("separation", 4)
	main_vb.add_child(_action_row)

	# 6. Inline Confirmation Overlay (Delete / Overwrite)
	_build_confirm_overlay()


func _build_ng_wizard_contents() -> void:
	var intro_box := PanelContainer.new()
	intro_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	intro_box.add_theme_stylebox_override("panel", _sb("recessed_slate_pill", 7.0, 3.0))
	_ng_view.add_child(intro_box)

	var intro_lbl := Label.new()
	intro_lbl.text = "Start the story again. Choose an empty slot to keep your Champion save."
	intro_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_lbl(intro_lbl, 5, Color("#BEEFFF"), false)
	intro_box.add_child(intro_lbl)

	# Source & Target Slot Pickers
	var pick_row := HBoxContainer.new()
	pick_row.add_theme_constant_override("separation", 6)
	_ng_view.add_child(pick_row)

	# Source Cleared Save
	var src_card := PanelContainer.new()
	src_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	src_card.add_theme_stylebox_override("panel", _sb("plaque_slate_row", 7.0, 3.0))
	pick_row.add_child(src_card)
	var src_hb := HBoxContainer.new()
	src_hb.add_theme_constant_override("separation", 3)
	src_card.add_child(src_hb)
	var src_prev := _make_btn("<", "slate", 22.0, 6)
	src_prev.add_theme_stylebox_override("normal", _sb("recessed_slate_pill", 5.0, 2.0))
	src_prev.pressed.connect(func() -> void: _cycle_ng_source(-1))
	src_hb.add_child(src_prev)
	_ng_src_lbl = Label.new()
	_ng_src_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ng_src_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ng_src_lbl.clip_text = true
	_style_lbl(_ng_src_lbl, 5, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	src_hb.add_child(_ng_src_lbl)
	var src_next := _make_btn(">", "slate", 22.0, 6)
	src_next.add_theme_stylebox_override("normal", _sb("recessed_slate_pill", 5.0, 2.0))
	src_next.pressed.connect(func() -> void: _cycle_ng_source(1))
	src_hb.add_child(src_next)

	# Target Save Slot
	var dst_card := PanelContainer.new()
	dst_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dst_card.add_theme_stylebox_override("panel", _sb("plaque_slate_row", 7.0, 3.0))
	pick_row.add_child(dst_card)
	var dst_hb := HBoxContainer.new()
	dst_hb.add_theme_constant_override("separation", 3)
	dst_card.add_child(dst_hb)
	var dst_prev := _make_btn("<", "slate", 22.0, 6)
	dst_prev.add_theme_stylebox_override("normal", _sb("recessed_slate_pill", 5.0, 2.0))
	dst_prev.pressed.connect(func() -> void: _cycle_ng_target(-1))
	dst_hb.add_child(dst_prev)
	_ng_dst_lbl = Label.new()
	_ng_dst_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ng_dst_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ng_dst_lbl.clip_text = true
	_style_lbl(_ng_dst_lbl, 5, Color("#76F0A8"), true)
	dst_hb.add_child(_ng_dst_lbl)
	var dst_next := _make_btn(">", "slate", 22.0, 6)
	dst_next.add_theme_stylebox_override("normal", _sb("recessed_slate_pill", 5.0, 2.0))
	dst_next.pressed.connect(func() -> void: _cycle_ng_target(1))
	dst_hb.add_child(dst_next)

	# 4 Carry-Over Option Rows
	var opt_defs := [
		{ "key": "carry_pokemon",    "label": "AmberBox at Lv. 5 (keep Shinies and fusions)" },
		{ "key": "carry_dex",        "label": "Carry Paleodex, Fusion Dex, Custom Sprites & Shiny Charm" },
		{ "key": "carry_unlocks",    "label": "Carry Money, BP, Relics, TMs, Wardrobe & DNA Splicers" },
		{ "key": "scaled_challenge", "label": "Harder battles (+20% per cycle, up to +60%)" },
	]
	_ng_opt_btns.clear()
	for od in opt_defs:
		var okey := str(od["key"])
		var row_p := PanelContainer.new()
		row_p.add_theme_stylebox_override("panel", _sb("plaque_slate_row", 7.0, 2.5))
		_ng_view.add_child(row_p)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		row_p.add_child(hb)
		var lbl := Label.new()
		lbl.text = str(od["label"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		_style_lbl(lbl, 5, MesozoicUIStyle.COL_CREAM_TEXT, false)
		hb.add_child(lbl)
		var tb := _make_btn("ON", "amber", 38.0, 5)
		tb.name = "NgOptBtn_%s" % okey
		tb.custom_minimum_size = Vector2(38.0, 14.0)
		var cap_k := okey
		tb.pressed.connect(func() -> void: _toggle_ng_option(cap_k))
		hb.add_child(tb)
		_ng_opt_btns[okey] = tb

	_ng_summary_lbl = Label.new()
	_ng_summary_lbl.name = "NgPlusSummaryLabel"
	_ng_summary_lbl.clip_text = true
	_style_lbl(_ng_summary_lbl, 5, Color("#FFE288"), false)
	_ng_view.add_child(_ng_summary_lbl)


func _build_confirm_overlay() -> void:
	_confirm_overlay = Control.new()
	_confirm_overlay.name = "SaveSlotsConfirmOverlay"
	_confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.visible = false
	_confirm_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_confirm_overlay)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.02, 0.02, 0.04, 0.72)
	_confirm_overlay.add_child(scrim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(cc)

	var dlg := PanelContainer.new()
	dlg.custom_minimum_size = Vector2(238.0, 88.0)
	dlg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dlg.add_theme_stylebox_override("panel", _sb("frame_bronze_outer", 12.0, 9.0))
	cc.add_child(dlg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	dlg.add_child(vb)

	_confirm_title_lbl = Label.new()
	_confirm_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(_confirm_title_lbl, 8, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	vb.add_child(_confirm_title_lbl)

	_confirm_body_lbl = Label.new()
	_confirm_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_lbl(_confirm_body_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT, false)
	vb.add_child(_confirm_body_lbl)

	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	vb.add_child(brow)

	_confirm_ok_btn = _make_btn("CONFIRM", "crimson", 80.0, 6)
	_confirm_ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_ok_btn.pressed.connect(_execute_confirmed_action)
	brow.add_child(_confirm_ok_btn)

	_confirm_cancel_btn = _make_btn("CANCEL", "slate", 80.0, 6)
	_confirm_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_cancel_btn.pressed.connect(_hide_confirm)
	brow.add_child(_confirm_cancel_btn)


func _show_slots_list() -> void:
	_slots_view.visible = true
	_ng_view.visible = false
	if mode == "pause_save_load":
		_title_lbl.text = "SAVE / LOAD GAME FILES"
		_sub_lbl.text = "ACTIVE: SLOT %d" % (GameState.active_save_slot + 1)
	else:
		_title_lbl.text = "SAVE FILES & NEW GAME+"
		_sub_lbl.text = "4 SLOTS · INFINITE FUSION STYLE"
	_set_status("[W/S] Select Slot  •  [E/Enter] Confirm  •  [ESC] Close")
	_rebuild_slot_cards()
	_rebuild_slots_actions()


func _show_ng_wizard() -> void:
	_refresh_ng_defaults()
	if _ng_eligible_slots.is_empty():
		_set_status("Clear the League / Defeat the Champion on any save slot to unlock New Game+!")
		_show_slots_list()
		return
	_slots_view.visible = false
	_ng_view.visible = true
	_title_lbl.text = "NEW GAME+ SETUP (INFINITE FUSION)"
	_sub_lbl.text = "CARRY OVER COLLECTION"
	_set_status("[Click] Pick Slots & Carry-Over Rules  •  [E/Enter] Begin NG+  •  [ESC] Back")
	_refresh_ng_wizard_ui()
	_rebuild_ng_actions()


func _rebuild_slot_cards() -> void:
	for ch in _slots_view.get_children():
		_slots_view.remove_child(ch)
		ch.queue_free()
	_slot_cards.clear()

	var auto_prev := GameState.get_autosave_preview()
	var auto_exists := bool(auto_prev.get("exists", false))
	var auto_sel := (selected_slot == GameState.AUTOSAVE_SLOT_INDEX)
	var auto_card := PanelContainer.new()
	auto_card.name = "SaveSlotCard_AutoSave"
	auto_card.custom_minimum_size = Vector2(0.0, 26.0)
	auto_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	auto_card.mouse_filter = Control.MOUSE_FILTER_STOP
	auto_card.add_theme_stylebox_override("panel", _sb("plaque_amber_selected" if auto_sel else "recessed_slate_pill", 8.0, 2.5))
	auto_card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			select_slot(GameState.AUTOSAVE_SLOT_INDEX)
	)
	_slots_view.add_child(auto_card)
	_slot_cards.append(auto_card)

	var ahb := HBoxContainer.new()
	ahb.add_theme_constant_override("separation", 6)
	ahb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_card.add_child(ahb)

	var ab_pill := PanelContainer.new()
	ab_pill.custom_minimum_size = Vector2(46.0, 20.0)
	ab_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ab_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ab_pill.add_theme_stylebox_override("panel", _sb("header_bronze_bar" if auto_sel else "plaque_slate_row", 3.0, 1.5))
	ahb.add_child(ab_pill)

	var ab_lbl := Label.new()
	ab_lbl.text = "AUTO"
	ab_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ab_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ab_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_lbl(ab_lbl, 6, Color("#7CF6FF") if auto_exists else Color("#8F887A"), true)
	ab_pill.add_child(ab_lbl)

	if not auto_exists:
		var a_emp := Label.new()
		a_emp.text = "AUTO-SAVE (SEPARATE CRASH BACKUP) — Automatically updates on zone change & battle!"
		a_emp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a_emp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		a_emp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_lbl(a_emp, 5, Color("#88A4B4"), false)
		ahb.add_child(a_emp)
	else:
		var a_vb := VBoxContainer.new()
		a_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		a_vb.add_theme_constant_override("separation", 0)
		a_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ahb.add_child(a_vb)

		var a_top := Label.new()
		var a_ts := str(auto_prev.get("saved_timestamp", "")).strip_edges()
		var ts_part := (" · " + a_ts.substr(11, 5)) if a_ts.length() >= 16 else ""
		a_top.text = "AUTO-SAVE BACKUP · %s%s · TIME %s" % [str(auto_prev.get("trainer_name", "SCOUT")).to_upper(), ts_part, str(auto_prev.get("playtime_formatted", "00:00"))]
		a_top.clip_text = true
		a_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_lbl(a_top, 5, Color("#7CF6FF"), true)
		a_vb.add_child(a_top)

		var a_meta := Label.new()
		a_meta.text = "%s · CRESTS %d/%d · DEX %d (Separate from Slots 1-4)" % [
			str(auto_prev.get("location_name", "Basalt Haven")).to_upper(),
			int(auto_prev.get("trials_cleared", 0)),
			int(auto_prev.get("total_trials", 8)),
			int(auto_prev.get("paleodex_caught", 0)),
		]
		a_meta.clip_text = true
		a_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_lbl(a_meta, 5, Color("#D6ECF4"), false)
		a_vb.add_child(a_meta)

	var previews := GameState.get_all_save_slot_previews()
	for i in range(previews.size()):
		var prev := previews[i]
		var exists := bool(prev.get("exists", false))
		var is_sel := (i == selected_slot)
		var is_active := (i == GameState.active_save_slot)

		var card := PanelContainer.new()
		card.name = "SaveSlotCard_%d" % i
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.add_theme_stylebox_override("panel", _sb("plaque_amber_selected" if is_sel else "plaque_slate_row", 8.0, 3.0))
		var cap_i := i
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				select_slot(cap_i)
		)
		_slots_view.add_child(card)
		_slot_cards.append(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hb)

		# Left Slot Badge Pill
		var badge_p := PanelContainer.new()
		badge_p.custom_minimum_size = Vector2(46.0, 24.0)
		badge_p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_p.add_theme_stylebox_override("panel", _sb("header_bronze_bar" if is_sel else "recessed_slate_pill", 4.0, 2.0))
		hb.add_child(badge_p)

		var bvb := VBoxContainer.new()
		bvb.alignment = BoxContainer.ALIGNMENT_CENTER
		bvb.add_theme_constant_override("separation", 0)
		bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_p.add_child(bvb)

		var sl_lbl := Label.new()
		sl_lbl.text = "SLOT %d" % (i + 1)
		sl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_lbl(sl_lbl, 6, MesozoicUIStyle.COL_AMBER_BRIGHT if is_sel else MesozoicUIStyle.COL_CREAM_TEXT, true)
		bvb.add_child(sl_lbl)

		if is_active and mode == "pause_save_load":
			var act_lbl := Label.new()
			act_lbl.text = "ACTIVE"
			act_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			act_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_lbl(act_lbl, 4, Color("#62F0A0"), false)
			bvb.add_child(act_lbl)

		if not exists:
			var emp_lbl := Label.new()
			emp_lbl.text = "— EMPTY SAVE SLOT —   (Start New Game, Save Here, or Launch NG+)"
			emp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			emp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			emp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_lbl(emp_lbl, 5, Color("#8F887A"), false)
			hb.add_child(emp_lbl)
		else:
			var info_vb := VBoxContainer.new()
			info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			info_vb.add_theme_constant_override("separation", 1)
			info_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(info_vb)

			var top_r := HBoxContainer.new()
			top_r.add_theme_constant_override("separation", 4)
			top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			info_vb.add_child(top_r)

			var tname := str(prev.get("trainer_name", "SCOUT")).to_upper()
			var ng_c := int(prev.get("ng_plus_cycle", 0))
			var ng_tag := (" [NG+%d]" % ng_c) if ng_c > 1 else (" [NG+]" if ng_c == 1 else "")
			var champ_tag := " ★" if bool(prev.get("ng_plus_eligible", false)) else ""
			var ext_tag := " [EXT]" if bool(prev.get("is_extinction_mode", false)) else ""
			var nm_lbl := Label.new()
			nm_lbl.text = "%s%s%s%s" % [tname, ng_tag, champ_tag, ext_tag]
			nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm_lbl.clip_text = true
			nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_lbl(nm_lbl, 6, Color("#76F4FF") if ng_c > 0 else MesozoicUIStyle.COL_AMBER_BRIGHT, true)
			top_r.add_child(nm_lbl)

			var tm_lbl := Label.new()
			tm_lbl.text = "TIME %s" % str(prev.get("playtime_formatted", "00:00"))
			tm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_lbl(tm_lbl, 5, MesozoicUIStyle.COL_CREAM_TEXT, false)
			top_r.add_child(tm_lbl)

			var meta_lbl := Label.new()
			meta_lbl.text = "%s · CRESTS %d/%d · DEX %d · BOX %d" % [
				str(prev.get("location_name", "Basalt Haven")).to_upper(),
				int(prev.get("trials_cleared", 0)),
				int(prev.get("total_trials", 8)),
				int(prev.get("paleodex_caught", 0)),
				int(prev.get("box_count", 0)),
			]
			meta_lbl.clip_text = true
			meta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_style_lbl(meta_lbl, 4, Color("#D6CBB4"), false)
			info_vb.add_child(meta_lbl)

			# Right: 6 Mini Party Sprites
			var party_hb := HBoxContainer.new()
			party_hb.add_theme_constant_override("separation", 2)
			party_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			party_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(party_hb)
			var plist: Array = prev.get("party_species", []) as Array
			for pi in range(mini(6, plist.size())):
				var pe: Dictionary = plist[pi] as Dictionary
				var sp_id := str(pe.get("species_id", "kindlony"))
				var ico := TextureRect.new()
				ico.custom_minimum_size = Vector2(18.0, 18.0)
				ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var pe_vis_id := DeoxysFormDB.resolve_effective_visual_species_id(pe) if DeoxysFormDB.is_deoxys_member(pe) else sp_id
				var pe_vis: Dictionary = pe.duplicate()
				if pe_vis_id != sp_id:
					pe_vis["species_id"] = pe_vis_id
				FusionSpriteBuilder.apply_creature_icon(ico, pe_vis)
				if ico.texture == null:
					ico.texture = FusionSpriteBuilder.normalize_full_body_icon_texture(BW2SpriteAtlas.get_species_texture(pe_vis_id))
				party_hb.add_child(ico)


func _rebuild_slots_actions() -> void:
	for ch in _action_row.get_children():
		_action_row.remove_child(ch)
		ch.queue_free()

	var is_auto := (selected_slot == GameState.AUTOSAVE_SLOT_INDEX)
	var sel_path := GameState.AUTOSAVE_PATH if is_auto else GameState.get_save_slot_path(selected_slot)
	var sel_exists := GameState.has_save_file(sel_path)
	var any_ng := GameState.has_any_ng_plus_eligible_slot()

	if is_auto:
		var load_auto_btn := _make_btn("LOAD AUTO-SAVE BACKUP [E]", "amber", 150.0, 6)
		load_auto_btn.name = "SaveSlotBtn_LoadAutoSave"
		load_auto_btn.disabled = not sel_exists
		load_auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		load_auto_btn.pressed.connect(_on_load_selected_pressed)
		_action_row.add_child(load_auto_btn)
		if mode == "pause_save_load":
			var man_hint := _make_btn("MANUAL SAVE -> PICK SLOT 1-4", "slate", 120.0, 5)
			man_hint.disabled = true
			_action_row.add_child(man_hint)
		return

	if mode == "pause_save_load":
		var save_btn := _make_btn("SAVE TO SLOT %d [E]" % (selected_slot + 1), "amber", 110.0, 6)
		save_btn.name = "SaveSlotBtn_Save"
		save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		save_btn.pressed.connect(_on_pause_save_pressed)
		_action_row.add_child(save_btn)

		var load_btn := _make_btn("LOAD SLOT %d" % (selected_slot + 1), "slate", 82.0, 6)
		load_btn.name = "SaveSlotBtn_Load"
		load_btn.disabled = not sel_exists
		load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		load_btn.pressed.connect(_on_load_selected_pressed)
		_action_row.add_child(load_btn)

		var del_btn := _make_btn("DELETE", "crimson", 54.0, 6)
		del_btn.name = "SaveSlotBtn_Delete"
		del_btn.disabled = not sel_exists
		del_btn.pressed.connect(_on_delete_selected_pressed)
		_action_row.add_child(del_btn)
	else:
		var cont_btn := _make_btn("LOAD SLOT %d" % (selected_slot + 1), "amber", 82.0, 6)
		cont_btn.name = "SaveSlotBtn_Continue"
		cont_btn.disabled = not sel_exists
		cont_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cont_btn.pressed.connect(_on_load_selected_pressed)
		_action_row.add_child(cont_btn)

		var new_btn := _make_btn("NEW GAME", "slate", 66.0, 6)
		new_btn.name = "SaveSlotBtn_NewGame"
		new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		new_btn.pressed.connect(_on_new_game_selected_pressed)
		_action_row.add_child(new_btn)

		var ng_btn := _make_btn("NEW GAME+", "amber" if any_ng else "slate", 70.0, 6)
		ng_btn.name = "SaveSlotBtn_NewGamePlus"
		ng_btn.disabled = not any_ng
		ng_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ng_btn.pressed.connect(_show_ng_wizard)
		_action_row.add_child(ng_btn)

		var copy_btn := _make_btn("COPY", "slate", 42.0, 6)
		copy_btn.name = "SaveSlotBtn_Copy"
		copy_btn.disabled = not sel_exists
		copy_btn.pressed.connect(_on_copy_selected_pressed)
		_action_row.add_child(copy_btn)

		var del_btn := _make_btn("DEL", "crimson", 36.0, 6)
		del_btn.name = "SaveSlotBtn_Delete"
		del_btn.disabled = not sel_exists
		del_btn.pressed.connect(_on_delete_selected_pressed)
		_action_row.add_child(del_btn)


func _rebuild_ng_actions() -> void:
	for ch in _action_row.get_children():
		_action_row.remove_child(ch)
		ch.queue_free()

	var back_btn := _make_btn("BACK TO SLOTS", "slate", 92.0, 6)
	back_btn.pressed.connect(func() -> void:
		if mode == "ng_plus_setup":
			mode = "title_manage"
		_show_slots_list()
	)
	_action_row.add_child(back_btn)

	var launch_btn := _make_btn("BEGIN NEW GAME+ [E]", "amber", 150.0, 6)
	launch_btn.name = "NgPlusLaunchButton"
	launch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	launch_btn.pressed.connect(_on_ng_launch_pressed)
	_action_row.add_child(launch_btn)


func _refresh_ng_wizard_ui() -> void:
	var src_prev := GameState.get_save_preview(GameState.get_save_slot_path(_ng_source_slot))
	var dst_exists := GameState.has_save_file(GameState.get_save_slot_path(_ng_target_slot))
	var next_cycle := int(src_prev.get("ng_plus_cycle", 0)) + 1
	var total_mon := (src_prev.get("party_species", []) as Array).size() + int(src_prev.get("box_count", 0))
	if is_instance_valid(_ng_src_lbl):
		_ng_src_lbl.text = "FROM: SLOT %d (%s)" % [_ng_source_slot + 1, str(src_prev.get("trainer_name", "SCOUT")).to_upper()]
	if is_instance_valid(_ng_dst_lbl):
		_ng_dst_lbl.text = "TO: SLOT %d (%s)" % [_ng_target_slot + 1, "OVERWRITE" if dst_exists else "EMPTY"]
	var opt_states := {
		"carry_pokemon": _ng_carry_pokemon,
		"carry_dex": _ng_carry_dex,
		"carry_unlocks": _ng_carry_unlocks,
		"scaled_challenge": _ng_scaled_challenge,
	}
	for k in opt_states.keys():
		var b := _ng_opt_btns.get(k) as Button
		if is_instance_valid(b):
			var on := bool(opt_states[k])
			b.text = "ON" if on else "OFF"
			b.add_theme_stylebox_override("normal", _sb("plaque_amber_selected" if on else "recessed_slate_pill", 6.0, 2.0))
			b.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if on else Color("#8E887C"))
	if is_instance_valid(_ng_summary_lbl):
		var cyc_lbl := "NG+" if next_cycle == 1 else ("NG+%d" % next_cycle)
		_ng_summary_lbl.text = "%s  •  %d Pokémon in storage  •  A new Shiny Legendary awaits" % [cyc_lbl, total_mon if _ng_carry_pokemon else 0]


func _cycle_ng_source(delta: int) -> void:
	if _ng_eligible_slots.is_empty():
		return
	var idx := _ng_eligible_slots.find(_ng_source_slot)
	if idx < 0:
		idx = 0
	_ng_source_slot = _ng_eligible_slots[posmod(idx + delta, _ng_eligible_slots.size())]
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_ng_wizard_ui()


func _cycle_ng_target(delta: int) -> void:
	_ng_target_slot = posmod(_ng_target_slot + delta, GameState.SAVE_SLOT_COUNT)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_ng_wizard_ui()


func _toggle_ng_option(key: String) -> void:
	match key:
		"carry_pokemon":
			_ng_carry_pokemon = not _ng_carry_pokemon
		"carry_dex":
			_ng_carry_dex = not _ng_carry_dex
		"carry_unlocks":
			_ng_carry_unlocks = not _ng_carry_unlocks
		"scaled_challenge":
			_ng_scaled_challenge = not _ng_scaled_challenge
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_ng_wizard_ui()


func select_slot(slot_idx: int) -> void:
	if slot_idx == GameState.AUTOSAVE_SLOT_INDEX:
		selected_slot = GameState.AUTOSAVE_SLOT_INDEX
	else:
		selected_slot = clampi(slot_idx, 0, GameState.SAVE_SLOT_COUNT - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.5)
	if selected_slot >= 0:
		slot_changed.emit(selected_slot)
	_rebuild_slot_cards()
	_rebuild_slots_actions()


func _step_slot_selection(delta: int) -> void:
	var order: Array[int] = [GameState.AUTOSAVE_SLOT_INDEX]
	for i in range(GameState.SAVE_SLOT_COUNT):
		order.append(i)
	var cur := order.find(selected_slot)
	if cur < 0:
		cur = 1
	select_slot(order[posmod(cur + delta, order.size())])


func _on_pause_save_pressed() -> void:
	var target_exists := GameState.has_save_file(GameState.get_save_slot_path(selected_slot))
	if target_exists and selected_slot != GameState.active_save_slot:
		_show_confirm("overwrite_save", selected_slot, "OVERWRITE SLOT %d?" % (selected_slot + 1), "Replace the save file in Slot %d with your current adventure?" % (selected_slot + 1))
		return
	_commit_save_to_slot(selected_slot)


func _commit_save_to_slot(slot_idx: int) -> void:
	var path := GameState.get_save_slot_path(slot_idx)
	if GameState.save_game(path):
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.0, -1.0)
		var ng_tag := (" (NG+%d)" % GameState.ng_plus_cycle) if GameState.ng_plus_cycle > 1 else (" (NG+)" if GameState.ng_plus_cycle == 1 else "")
		_set_status("★ SAVED TO SLOT %d%s!" % [slot_idx + 1, ng_tag])
		_sub_lbl.text = "ACTIVE: SLOT %d" % (slot_idx + 1)
		_rebuild_slot_cards()
		_rebuild_slots_actions()
		slot_saved.emit(slot_idx)
	else:
		_set_status("Save failed for Slot %d." % (slot_idx + 1))


func _on_load_selected_pressed() -> void:
	if not GameState.has_save_file(GameState.get_save_slot_path(selected_slot)):
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -2.0)
	var target_s := selected_slot
	load_slot_requested.emit(target_s)
	queue_free()


func _on_new_game_selected_pressed() -> void:
	var exists := GameState.has_save_file(GameState.get_save_slot_path(selected_slot))
	if exists:
		_show_confirm("overwrite_new_game", selected_slot, "OVERWRITE SLOT %d?" % (selected_slot + 1), "Starting a New Game here will replace Slot %d's existing progress." % (selected_slot + 1))
		return
	new_game_slot_requested.emit(selected_slot, false)
	queue_free()


func _on_copy_selected_pressed() -> void:
	var dst := -1
	for i in range(GameState.SAVE_SLOT_COUNT):
		if not GameState.has_save_file(GameState.get_save_slot_path(i)):
			dst = i
			break
	if dst < 0:
		_set_status("All 4 slots are occupied. Delete a slot first to copy.")
		return
	if GameState.copy_save_slot(selected_slot, dst):
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.0, -2.0)
		_set_status("Copied Slot %d -> Slot %d!" % [selected_slot + 1, dst + 1])
		_rebuild_slot_cards()
		_rebuild_slots_actions()


func _on_delete_selected_pressed() -> void:
	if not GameState.has_save_file(GameState.get_save_slot_path(selected_slot)):
		return
	_show_confirm("delete", selected_slot, "DELETE SLOT %d?" % (selected_slot + 1), "Permanently erase Save Slot %d? This cannot be undone." % (selected_slot + 1))


func _on_ng_launch_pressed() -> void:
	if GameState.has_save_file(GameState.get_save_slot_path(_ng_target_slot)):
		var warning := "Replace the existing save in slot %d with your new run?" % (_ng_target_slot + 1)
		if _ng_target_slot == _ng_source_slot:
			warning = "This will replace your Champion save. Choose an empty slot to keep both journeys."
		_show_confirm("overwrite_ng", _ng_target_slot, "START NEW GAME+ IN SLOT %d?" % (_ng_target_slot + 1), warning)
		return
	_emit_ng_confirmed()


func _emit_ng_confirmed() -> void:
	var opts := {
		"carry_pokemon": _ng_carry_pokemon,
		"carry_dex": _ng_carry_dex,
		"carry_unlocks": _ng_carry_unlocks,
		"scaled_challenge": _ng_scaled_challenge,
	}
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -1.5)
	ng_plus_confirmed.emit(_ng_source_slot, _ng_target_slot, opts)
	queue_free()


func _show_confirm(kind: String, slot_idx: int, title_txt: String, body_txt: String) -> void:
	_confirm_kind = kind
	_confirm_target_slot = slot_idx
	_confirm_title_lbl.text = title_txt
	_confirm_body_lbl.text = body_txt
	_confirm_overlay.visible = true


func _hide_confirm() -> void:
	_confirm_kind = ""
	_confirm_overlay.visible = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.5)


func _execute_confirmed_action() -> void:
	var k := _confirm_kind
	var slot_i := _confirm_target_slot
	_confirm_kind = ""
	_confirm_overlay.visible = false
	match k:
		"delete":
			GameState.delete_save_slot(slot_i)
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.0, -2.0)
			_set_status("Deleted Save Slot %d." % (slot_i + 1))
			_refresh_ng_defaults()
			_rebuild_slot_cards()
			_rebuild_slots_actions()
		"overwrite_save":
			_commit_save_to_slot(slot_i)
		"overwrite_new_game":
			new_game_slot_requested.emit(slot_i, true)
			queue_free()
		"overwrite_ng":
			_emit_ng_confirmed()


func _set_status(msg: String) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg


func close_modal() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _confirm_overlay.visible:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_hide_confirm()
		elif event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_execute_confirmed_action()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _ng_view.visible and mode != "ng_plus_setup":
			_show_slots_list()
		else:
			close_modal()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if _slots_view.visible:
				if k.keycode in [KEY_W, KEY_UP]:
					get_viewport().set_input_as_handled()
					_step_slot_selection(-1)
				elif k.keycode in [KEY_S, KEY_DOWN]:
					get_viewport().set_input_as_handled()
					_step_slot_selection(1)
				elif k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
					get_viewport().set_input_as_handled()
					if selected_slot == GameState.AUTOSAVE_SLOT_INDEX:
						if GameState.has_autosave():
							_on_load_selected_pressed()
					elif mode == "pause_save_load":
						_on_pause_save_pressed()
					elif GameState.has_save_file(GameState.get_save_slot_path(selected_slot)):
						_on_load_selected_pressed()
					else:
						_on_new_game_selected_pressed()
			elif _ng_view.visible:
				if k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
					get_viewport().set_input_as_handled()
					_on_ng_launch_pressed()
