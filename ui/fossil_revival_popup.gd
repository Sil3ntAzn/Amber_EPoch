class_name FossilRevivalPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Fossil Revival Matrix Terminal.
## 3-Panel Storm-Glass Layout:
##   Left:   Unearthed Fossils List (qty badge, Era tag, empty-state guidance)
##   Center: Revival Chamber Preview (DNA/amber-helix HUD ring, silhouette, predicted species, lore)
##   Right:  Primal vs. Tech Relic Infusion (NONE / PRIMAL RELIC / TECH MODULE + free prototype)
## Features a 1.8s converging-ring + white-amber flash Revival Sequence and summary card.

signal revival_started(fossil_item_id: String, relic_id: String)
signal revival_completed(result: Dictionary)
signal closed

const INFUSION_PATHS: Array[String] = ["none", "primal", "tech"]

@export var revival_anim_duration: float = 1.8
@export var auto_save_on_revive: bool = true
@export var pixel_font: Font

var _owned_fossils: Array[String] = []
var _selected_fossil_idx: int = 0
var _selected_path_idx: int = 0 # 0=none, 1=primal, 2=tech
var _available_relics_for_path: Array[String] = []
var _selected_relic_idx: int = 0
var _using_prototype_relic: bool = false
var _is_reviving: bool = false

var _fossil_list_box: VBoxContainer = null
var _chamber_view: _RevivalChamberCanvas = null
var _species_lbl: Label = null
var _lore_lbl: Label = null
var _path_btns: Array[Button] = []
var _relic_cycle_btn: Button = null
var _relic_preview_lbl: Label = null
var _prototype_tag_lbl: Label = null
var _initiate_btn: Button = null
var _close_btn: Button = null

var _summary_panel: PanelContainer = null
var _summary_title_lbl: Label = null
var _summary_detail_lbl: Label = null
var _summary_ok_btn: Button = null


var lab_name := "PROF. VON VALENCIUS'S LAB"


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 89
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_refresh_fossils()
	if is_instance_valid(_initiate_btn) and not _initiate_btn.disabled:
		_initiate_btn.grab_focus()
	elif is_instance_valid(_close_btn):
		_close_btn.grab_focus()


func get_selected_fossil_id() -> String:
	if _owned_fossils.is_empty():
		return ""
	return _owned_fossils[clampi(_selected_fossil_idx, 0, _owned_fossils.size() - 1)]


func get_selected_infusion_path() -> String:
	return INFUSION_PATHS[clampi(_selected_path_idx, 0, INFUSION_PATHS.size() - 1)]


func get_selected_relic_id() -> String:
	if _selected_path_idx == 0 or _available_relics_for_path.is_empty():
		return ""
	return _available_relics_for_path[clampi(_selected_relic_idx, 0, _available_relics_for_path.size() - 1)]


func select_fossil_index(idx: int) -> void:
	if _is_reviving or _owned_fossils.is_empty():
		return
	_selected_fossil_idx = posmod(idx, _owned_fossils.size())
	BattleSFX.play_cue("confirm", self)
	_refresh_chamber_preview()
	_rebuild_fossil_buttons()


func select_infusion_path(path_idx: int) -> void:
	if _is_reviving:
		return
	_selected_path_idx = posmod(path_idx, INFUSION_PATHS.size())
	_selected_relic_idx = 0
	BattleSFX.play_cue("confirm", self)
	_refresh_relic_panel()


func cycle_relic_choice() -> void:
	if _is_reviving or _available_relics_for_path.is_empty():
		return
	_selected_relic_idx = (_selected_relic_idx + 1) % _available_relics_for_path.size()
	BattleSFX.play_cue("confirm", self)
	_refresh_relic_panel()


func initiate_revival() -> void:
	if _is_reviving or _owned_fossils.is_empty():
		return
	var item_id := get_selected_fossil_id()
	if item_id == "slightly_warm_rock":
		GameState.remove_item("slightly_warm_rock", 1)
		GameState.gold += 500
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast("Lab Tech: \"*sigh*... He got you too, huh? Here's your 500G back.\"")
		_refresh_fossils()
		return
	var f_id := item_id
	var r_id := get_selected_relic_id()
	var use_proto := _using_prototype_relic
	_is_reviving = true
	_initiate_btn.disabled = true
	_close_btn.disabled = true
	_summary_panel.visible = false

	revival_started.emit(f_id, r_id)
	BattleSFX.play_cue("door_slide", self)

	# 1.8s Procedural Revival Sequence: converging amber/cyan rings -> white-amber flash -> cry SFX
	var dur := maxf(0.12, revival_anim_duration)
	_chamber_view.start_revival_fx(dur)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_chamber_view, "converge_t", 1.0, dur * 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_chamber_view.flash_alpha = 1.0
		BattleSFX.play_cue("orb_pop", self)
		BattleSFX.play_cue("creature_cry", self)
	)
	tw.tween_property(_chamber_view, "flash_alpha", 0.0, dur * 0.22).set_trans(Tween.TRANS_SINE)
	await tw.finished

	var res := GameState.revive_fossil(f_id, r_id, use_proto, auto_save_on_revive)
	_is_reviving = false
	_close_btn.disabled = false

	if bool(res.get("ok", false)):
		BattleSFX.play_cue("level_up", self)
		_chamber_view.reveal_revived_species(str(res["species_id"]), bool(res.get("is_shiny", false)))
		_show_summary_card(res)
		revival_completed.emit(res)

	_refresh_fossils()


func close() -> void:
	if _is_reviving:
		return
	BattleSFX.play_cue("cancel", self)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _is_reviving:
		return
	if is_instance_valid(_summary_panel) and _summary_panel.visible:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_dismiss_summary_card()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("ui_page_up") or event.is_action_pressed("ui_page_down"):
		get_viewport().set_input_as_handled()
		var scroll := _fossil_list_box.get_parent() as ScrollContainer
		var step := maxi(1, int(scroll.size.y) - 16)
		scroll.scroll_vertical += step if event.is_action_pressed("ui_page_down") else -step
	elif event.is_action_pressed("ui_up") and not _owned_fossils.is_empty():
		get_viewport().set_input_as_handled()
		select_fossil_index(_selected_fossil_idx - 1)
	elif event.is_action_pressed("ui_down") and not _owned_fossils.is_empty():
		get_viewport().set_input_as_handled()
		select_fossil_index(_selected_fossil_idx + 1)
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		select_infusion_path(_selected_path_idx - 1)
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		select_infusion_path(_selected_path_idx + 1)


func _show_summary_card(res: Dictionary) -> void:
	var dest_txt := "Added to Party!" if str(res["destination"]) == "party" else "Party Full — Sent to AmberBox!"
	var shiny_str := " ★SHINY" if bool(res.get("is_shiny", false)) else ""
	_summary_title_lbl.text = "%s%s  LV.%d  REVIVED!" % [
		str(res["display_name"]).to_upper(), shiny_str, int(res["level"])
	]
	var relic_id := str(res.get("relic_id", ""))
	var relic_line := ""
	if not relic_id.is_empty() and GameState.REVIVAL_RELIC_OPTIONS.has(relic_id):
		var r_name := str((GameState.REVIVAL_RELIC_OPTIONS[relic_id] as Dictionary)["display_name"])
		relic_line = "Infused Relic: %s\n" % r_name
	_summary_detail_lbl.text = "%s%s" % [relic_line, dest_txt]
	_summary_panel.visible = true
	if is_instance_valid(_summary_ok_btn):
		_summary_ok_btn.grab_focus()


func _dismiss_summary_card() -> void:
	_summary_panel.visible = false
	if is_instance_valid(_initiate_btn) and not _initiate_btn.disabled:
		_initiate_btn.grab_focus()
	elif is_instance_valid(_close_btn):
		_close_btn.grab_focus()


func _refresh_fossils() -> void:
	_owned_fossils = GameState.get_owned_fossil_item_ids()
	if int(GameState.bag.get("slightly_warm_rock", 0)) > 0 and not _owned_fossils.has("slightly_warm_rock"):
		_owned_fossils.append("slightly_warm_rock")
	if _selected_fossil_idx >= _owned_fossils.size():
		_selected_fossil_idx = maxi(0, _owned_fossils.size() - 1)
	_rebuild_fossil_buttons()
	_refresh_chamber_preview()
	_refresh_relic_panel()
	if is_instance_valid(_initiate_btn):
		_initiate_btn.disabled = _owned_fossils.is_empty() or _is_reviving


func _rebuild_fossil_buttons() -> void:
	for child in _fossil_list_box.get_children():
		_fossil_list_box.remove_child(child)
		child.queue_free()

	if _owned_fossils.is_empty():
		var empty := Label.new()
		empty.text = "NO FOSSILS IN BAG.\nLook for marked rocks at these sites."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(empty, 6, Color(0.62, 0.72, 0.84))
		_fossil_list_box.add_child(empty)

	for i in range(_owned_fossils.size()):
		var f_id := _owned_fossils[i]
		var qty := int(GameState.bag.get(f_id, 0))
		var btn_label := ""
		var accent := Color(0.62, 0.56, 0.50)
		if f_id == "slightly_warm_rock":
			btn_label = "Slightly Warm Rock x%d [???]" % qty
		else:
			var meta: Dictionary = GameState.FOSSIL_CATALOG[f_id] as Dictionary
			var era := str(meta["era"]).to_upper().substr(0, 3)
			btn_label = "%s x%d [%s]" % [str(meta["display_name"]).replace(" Fossil", ""), qty, era]
			accent = meta["accent_color"] as Color
		var btn := _make_button(btn_label)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var is_sel := (i == _selected_fossil_idx)
		btn.add_theme_stylebox_override(
			"normal",
			_make_style(accent.darkened(0.68) if is_sel else Color(0.10, 0.14, 0.21), accent if is_sel else Color(0.32, 0.40, 0.52), 2 if is_sel else 1, 2)
		)
		btn.pressed.connect(select_fossil_index.bind(i))
		_fossil_list_box.add_child(btn)
		if is_sel:
			_reveal_selected.call_deferred(btn)

	var guide := Label.new()
	var total := 0
	var finds := 0
	var revived := 0
	_style_label(guide, 6, MesozoicUIStyle.COL_AMBER_GOLD)
	_fossil_list_box.add_child(guide)
	for fossil_id in GameState.FOSSIL_CATALOG:
		var meta: Dictionary = GameState.FOSSIL_CATALOG[fossil_id]
		if not meta.has("deposit"):
			continue
		var note := Label.new()
		var recovered := GameState.is_pickup_collected("dig_" + str(meta.deposit))
		var restored := bool(GameState.get_flag("revived_" + str(fossil_id), false))
		total += 1
		finds += int(recovered)
		revived += int(restored)
		var status := ""
		if recovered:
			status = "Found"
		if restored:
			status = "Found & revived" if recovered else "Revived"
		elif _owned_fossils.has(fossil_id):
			status = "Found • In bag" if recovered else "In bag"
		note.text = "%s\n%s\n%s" % [meta.display_name, meta.district, meta.hint]
		if not status.is_empty():
			note.text += "\n" + status
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(note, 6, meta.accent_color.lightened(0.36))
		var inset := MarginContainer.new()
		inset.add_theme_constant_override("margin_right", 9)
		inset.add_child(note)
		_fossil_list_box.add_child(inset)
	guide.text = "DIG SITES   [PGUP/PGDN]\nFound %d/%d   Revived %d/%d" % [finds, total, revived, total]


func _reveal_selected(row: Button) -> void:
	# A fast second selection can replace all buttons before the deferred layout pass.
	if is_instance_valid(row) and is_instance_valid(_fossil_list_box) and row.get_parent() == _fossil_list_box:
		(_fossil_list_box.get_parent() as ScrollContainer).ensure_control_visible(row)


func _refresh_chamber_preview() -> void:
	if _owned_fossils.is_empty():
		_chamber_view.set_fossil_preview(null, Color(0.18, 0.92, 1.0), false)
		_species_lbl.text = "CHAMBER STANDBY"
		_lore_lbl.text = "Insert an unearthed fossil to decode its Mesozoic genome."
		return

	var f_id := get_selected_fossil_id()
	if f_id == "slightly_warm_rock":
		var rock_accent := Color(0.76, 0.64, 0.50)
		_chamber_view.set_fossil_preview(null, rock_accent, false)
		_species_lbl.text = "SLIGHTLY WARM ROCK (???)"
		_species_lbl.add_theme_color_override("font_color", rock_accent.lightened(0.20))
		_lore_lbl.text = "Sold as a '100% genuine Apex Fossil' for 500G. Hand it to the Lab Tech to inspect..."
		return
	var meta: Dictionary = GameState.FOSSIL_CATALOG[f_id] as Dictionary
	var sp_id := str(meta["species_id"])
	var sp_data: Dictionary = GameState.get_species_data(sp_id)
	var sp_name := str(sp_data.get("display_name", sp_id.capitalize())).to_upper()
	var types_arr: Array = sp_data.get("types", ["Normal"])
	var lv := GameState.get_fossil_revive_level(f_id)
	var accent: Color = meta["accent_color"] as Color

	_chamber_view.set_fossil_preview(BW2SpriteAtlas.get_species_texture(sp_id), accent, true)
	_species_lbl.text = "%s (%s) — LV.%d" % [sp_name, "/".join(types_arr).to_upper(), lv]
	_species_lbl.add_theme_color_override("font_color", accent.lightened(0.24))
	_lore_lbl.text = str(meta["lore_blurb"])


func _refresh_relic_panel() -> void:
	var path := get_selected_infusion_path()
	_using_prototype_relic = false
	_available_relics_for_path.clear()

	for i in range(_path_btns.size()):
		var active := (i == _selected_path_idx)
		var border := Color(0.45, 0.52, 0.64)
		if i == 1:
			border = Color(1.0, 0.68, 0.20)
		elif i == 2:
			border = Color(0.18, 0.92, 1.0)
		_path_btns[i].add_theme_stylebox_override(
			"normal",
			_make_style(border.darkened(0.72) if active else Color(0.10, 0.14, 0.21), border if active else Color(0.30, 0.38, 0.48), 2 if active else 1, 2)
		)

	if path == "none":
		_relic_cycle_btn.text = "NO INFUSION"
		_relic_cycle_btn.disabled = true
		_prototype_tag_lbl.text = ""
		_relic_preview_lbl.text = "Revive pure genome with no held relic."
		return

	var owned := GameState.get_owned_revival_relic_ids(path)
	if not owned.is_empty():
		_available_relics_for_path = owned
		_using_prototype_relic = false
	elif GameState.can_use_free_prototype_relic():
		# Free first-time lab prototype granted by Prof. Von Valencius
		for raw_id in GameState.REVIVAL_RELIC_OPTIONS.keys():
			var rid := str(raw_id)
			var r_meta: Dictionary = GameState.REVIVAL_RELIC_OPTIONS[rid] as Dictionary
			if str(r_meta["path"]) == path:
				_available_relics_for_path.append(rid)
		_using_prototype_relic = not _available_relics_for_path.is_empty()

	if _available_relics_for_path.is_empty():
		_relic_cycle_btn.text = "NONE OWNED"
		_relic_cycle_btn.disabled = true
		_prototype_tag_lbl.text = ""
		_relic_preview_lbl.text = "Find %s relics in ruins or Tech-Marts." % path.to_upper()
		return

	_selected_relic_idx = clampi(_selected_relic_idx, 0, _available_relics_for_path.size() - 1)
	var chosen_id := _available_relics_for_path[_selected_relic_idx]
	var meta: Dictionary = GameState.REVIVAL_RELIC_OPTIONS[chosen_id] as Dictionary
	var qty := int(GameState.bag.get(chosen_id, 0))
	_relic_cycle_btn.disabled = false
	_relic_cycle_btn.text = "%s (%s)" % [str(meta["display_name"]).to_upper(), "FREE" if _using_prototype_relic else ("x%d" % qty)]
	_prototype_tag_lbl.text = "★ FREE LAB PROTOTYPE!" if _using_prototype_relic else "CLICK TO CYCLE RELIC"
	_relic_preview_lbl.text = str(meta["preview"])


func _build_ui() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	var root := Control.new()
	root.name = "RevivalRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	var main_panel := PanelContainer.new()
	main_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, false))
	margin.add_child(main_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	main_panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title := Label.new()
	title.text = "FOSSIL REVIVAL MATRIX — " + lab_name
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, MesozoicUIStyle.COL_AMBER_BRIGHT)
	header.add_child(title)

	_close_btn = _make_button("CLOSE")
	MesozoicUIStyle.style_bronze_button(_close_btn, pixel_font, 6, false, true)
	_close_btn.custom_minimum_size = Vector2(54.0, 16.0)
	_close_btn.pressed.connect(close)
	header.add_child(_close_btn)

	# 3-Column Split (Left: Fossils | Center: Chamber | Right: Infusion)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 5)
	vbox.add_child(cols)

	# Left Panel — Unearthed Fossils
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(106.0, 0.0)
	left_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, MesozoicUIStyle.COL_BRONZE_DIM))
	cols.add_child(left_panel)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 3)
	left_panel.add_child(left_v)

	var l_hdr := Label.new()
	l_hdr.text = "UNEARTHED FOSSILS"
	_style_label(l_hdr, 6, MesozoicUIStyle.COL_AMBER_GOLD)
	left_v.add_child(l_hdr)

	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(l_scroll)
	left_v.add_child(l_scroll)

	_fossil_list_box = VBoxContainer.new()
	_fossil_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fossil_list_box.add_theme_constant_override("separation", 3)
	l_scroll.add_child(_fossil_list_box)

	# Center Panel — Revival Chamber Preview
	var center_panel := PanelContainer.new()
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, MesozoicUIStyle.COL_BRONZE_BORDER))
	cols.add_child(center_panel)

	var center_v := VBoxContainer.new()
	center_v.add_theme_constant_override("separation", 2)
	center_panel.add_child(center_v)

	_chamber_view = _RevivalChamberCanvas.new()
	_chamber_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_v.add_child(_chamber_view)

	_species_lbl = Label.new()
	_species_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_species_lbl, 7, MesozoicUIStyle.COL_AMBER_BRIGHT)
	center_v.add_child(_species_lbl)

	_lore_lbl = Label.new()
	_lore_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_lore_lbl, 6, MesozoicUIStyle.COL_MUTED_SAND)
	center_v.add_child(_lore_lbl)

	# Right Panel — Primal vs Tech Relic Infusion
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(114.0, 0.0)
	right_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, MesozoicUIStyle.COL_BRONZE_DIM))
	cols.add_child(right_panel)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 3)
	right_panel.add_child(right_v)

	var r_hdr := Label.new()
	r_hdr.text = "RELIC INFUSION"
	_style_label(r_hdr, 6, MesozoicUIStyle.COL_AMBER_GOLD)
	right_v.add_child(r_hdr)

	_path_btns.clear()
	var path_labels: Array[String] = ["NONE", "PRIMAL RELIC", "TECH MODULE"]
	for i in range(path_labels.size()):
		var pb := _make_button(path_labels[i])
		MesozoicUIStyle.style_bronze_button(pb, pixel_font, 6, i == 0)
		pb.custom_minimum_size = Vector2(0.0, 16.0)
		pb.pressed.connect(select_infusion_path.bind(i))
		right_v.add_child(pb)
		_path_btns.append(pb)

	_relic_cycle_btn = _make_button("NO INFUSION")
	MesozoicUIStyle.style_bronze_button(_relic_cycle_btn, pixel_font, 6, false)
	_relic_cycle_btn.custom_minimum_size = Vector2(0.0, 18.0)
	_relic_cycle_btn.pressed.connect(cycle_relic_choice)
	right_v.add_child(_relic_cycle_btn)

	_prototype_tag_lbl = Label.new()
	_prototype_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_prototype_tag_lbl, 6, MesozoicUIStyle.COL_AMBER_BRIGHT)
	right_v.add_child(_prototype_tag_lbl)

	_relic_preview_lbl = Label.new()
	_relic_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_relic_preview_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_label(_relic_preview_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT)
	right_v.add_child(_relic_preview_lbl)

	# Bottom Action Row
	_initiate_btn = _make_button("★  INITIATE REVIVAL")
	MesozoicUIStyle.style_bronze_button(_initiate_btn, pixel_font, 7, true)
	_initiate_btn.custom_minimum_size = Vector2(0.0, 20.0)
	_initiate_btn.pressed.connect(initiate_revival)
	vbox.add_child(_initiate_btn)

	# Summary Card Overlay shown after Revival completes
	_summary_panel = PanelContainer.new()
	_summary_panel.name = "RevivalSummaryCard"
	_summary_panel.visible = false
	_summary_panel.z_index = 25
	_summary_panel.position = Vector2(64.0, 74.0)
	_summary_panel.size = Vector2(256.0, 88.0)
	_summary_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.10, 0.17, 0.99), Color(1.0, 0.82, 0.26), 2, 8))
	root.add_child(_summary_panel)

	var s_v := VBoxContainer.new()
	s_v.add_theme_constant_override("separation", 5)
	_summary_panel.add_child(s_v)

	_summary_title_lbl = Label.new()
	_summary_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_summary_title_lbl, 9, Color(1.0, 0.92, 0.44))
	s_v.add_child(_summary_title_lbl)

	_summary_detail_lbl = Label.new()
	_summary_detail_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_summary_detail_lbl, 7, Color(0.62, 0.96, 1.0))
	s_v.add_child(_summary_detail_lbl)

	_summary_ok_btn = _make_button("AWESOME!  ▶")
	_summary_ok_btn.custom_minimum_size = Vector2(0.0, 18.0)
	_summary_ok_btn.pressed.connect(_dismiss_summary_card)
	s_v.add_child(_summary_ok_btn)


func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_style(Color(0.11, 0.15, 0.22), Color(0.36, 0.54, 0.72), 1, 2))
	btn.add_theme_stylebox_override("hover", _make_style(Color(0.18, 0.26, 0.38), Color(0.20, 0.92, 0.98), 1, 2))
	btn.add_theme_stylebox_override("focus", _make_style(Color(0.20, 0.30, 0.42), Color(1.0, 0.86, 0.30), 2, 2))
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	return btn


func _make_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.anti_aliasing = false
	s.set_border_width_all(border_w)
	s.set_content_margin_all(pad)
	return s


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


class _RevivalChamberCanvas extends Control:
	var converge_t: float = 0.0
	var flash_alpha: float = 0.0
	var _tex: Texture2D = null
	var _accent: Color = Color(1.0, 0.68, 0.22)
	var _silhouette_mode: bool = true
	var _is_shiny_reveal: bool = false
	var _is_animating: bool = false
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_fossil_preview(tex: Texture2D, accent: Color, silhouette: bool) -> void:
		_tex = tex
		_accent = accent
		_silhouette_mode = silhouette
		_is_shiny_reveal = false
		_is_animating = false
		converge_t = 0.0
		flash_alpha = 0.0
		queue_redraw()

	func start_revival_fx(_duration: float) -> void:
		_is_animating = true
		converge_t = 0.0
		flash_alpha = 0.0
		queue_redraw()

	func reveal_revived_species(species_id: String, is_shiny: bool) -> void:
		_tex = EvolutionCutscene.resolve_species_evo_texture(species_id, is_shiny)
		_silhouette_mode = false
		_is_shiny_reveal = is_shiny
		_is_animating = false
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var pulse := 0.68 + 0.32 * sin(_t * 3.8)
		var gold := Color("#FFE28A")
		var bronze := Color("#8C6239")
		var amber := Color("#F4A236")

		# Soft amber radial glow behind revival chamber
		for ri in range(3, 0, -1):
			draw_circle(center, 14.0 + float(ri) * 12.0, Color(0.96, 0.64, 0.21, 0.042 * pulse))

		# Procedural vertical amber-gold & bronze DNA-helix strands on chamber sides
		for side: float in [-1.0, 1.0]:
			var bx := center.x + side * (size.x * 0.36)
			for y in range(8, int(size.y) - 8, 6):
				var wave := sin(float(y) * 0.18 + _t * 4.2) * 5.0
				draw_line(Vector2(bx - wave, float(y)), Vector2(bx + wave, float(y)), Color(bronze.r, bronze.g, bronze.b, 0.55), 1.0)
				draw_rect(Rect2(bx - wave - 1.0, float(y) - 1.0, 2.0, 2.0), gold)
				draw_rect(Rect2(bx + wave - 1.0, float(y) - 1.0, 2.0, 2.0), amber)

		# Rotating Amber & Aged-Bronze Chamber Rings around silhouette
		var ring_r := lerpf(34.0, 12.0, converge_t) if _is_animating else 34.0
		draw_arc(center, ring_r, _t * 1.1, _t * 1.1 + PI * 1.45, 32, Color(_accent.r, _accent.g, _accent.b, 0.88 * pulse), 2.0)
		draw_arc(center, maxf(6.0, ring_r - 8.0), -_t * 1.7, -_t * 1.7 + PI * 1.3, 28, Color(gold.r, gold.g, gold.b, 0.72), 1.3)

		# Holographic silhouette or revealed revived creature
		if _tex != null:
			var sz := Vector2(54.0, 54.0)
			var tint := Color(0.08, 0.16, 0.24, 0.90).lerp(_accent, 0.30 * pulse) if _silhouette_mode else Color.WHITE
			draw_texture_rect(_tex, Rect2(center - sz * 0.5 + Vector2(0.0, sin(_t * 3.0) * 2.0), sz), false, tint)

		# Converging white-amber burst flash
		if flash_alpha > 0.01:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.94, 0.74, flash_alpha))
