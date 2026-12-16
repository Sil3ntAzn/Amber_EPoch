class_name PaleodexPopup
extends CanvasLayer

signal closed
signal tab_changed(tab_name: String)
signal preferred_sprite_selected(target_key: String, sprite_key: String)

enum DexTab {
	BASIN,
	NATIONAL,
	FUSION,
}

const TAB_LABELS: Array[String] = ["BASIN DEX", "NATIONAL DEX", "FUSION DEX"]

var _font: Font
var _active_tab: int = DexTab.BASIN
var _selected_id: String = ""

var _tab_btns: Array[Button] = []
var _counters_label: Label
var _list_box: VBoxContainer
var _detail_sprite: TextureRect
var _detail_title: Label
var _detail_status: Label
var _detail_types: Label
var _detail_blurb: Label
var _detail_evo: Label
var _stats_box: VBoxContainer
var _change_sprite_btn: Button = null
var _active_gallery: SpriteGalleryStrip = null


func _init(pixel_font: Font = null) -> void:
	_font = pixel_font
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	PortedDexLoader.ensure_loaded()
	_build_ui()
	if not GameState.paleodex_updated.is_connected(_on_paleodex_updated):
		GameState.paleodex_updated.connect(_on_paleodex_updated)
	if not GameState.fusion_dex_registered.is_connected(_on_fusion_dex_registered):
		GameState.fusion_dex_registered.connect(_on_fusion_dex_registered)
	_refresh_tab_buttons()
	_refresh_all()


func _exit_tree() -> void:
	if GameState.paleodex_updated.is_connected(_on_paleodex_updated):
		GameState.paleodex_updated.disconnect(_on_paleodex_updated)
	if GameState.fusion_dex_registered.is_connected(_on_fusion_dex_registered):
		GameState.fusion_dex_registered.disconnect(_on_fusion_dex_registered)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_active_gallery):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_Q:
				get_viewport().set_input_as_handled()
				set_tab(posmod(_active_tab - 1, TAB_LABELS.size()))
			elif k.keycode == KEY_E or k.keycode == KEY_TAB:
				get_viewport().set_input_as_handled()
				set_tab(posmod(_active_tab + 1, TAB_LABELS.size()))
			elif k.keycode == KEY_S:
				if is_instance_valid(_change_sprite_btn) and not _change_sprite_btn.disabled:
					get_viewport().set_input_as_handled()
					open_sprite_gallery()


func _on_paleodex_updated(_species_id: String, _entry: Dictionary) -> void:
	_refresh_all()


func _on_fusion_dex_registered(_fusion_key: String) -> void:
	if _active_tab == DexTab.FUSION:
		_refresh_all()


func get_active_tab() -> int:
	return _active_tab


func get_active_tab_name() -> String:
	return TAB_LABELS[clampi(_active_tab, 0, TAB_LABELS.size() - 1)]


func set_tab(tab_idx: int) -> void:
	var clamped := clampi(tab_idx, 0, TAB_LABELS.size() - 1)
	if clamped == _active_tab:
		return
	_active_tab = clamped
	_selected_id = ""
	_refresh_tab_buttons()
	_refresh_all()
	tab_changed.emit(get_active_tab_name())


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.07, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var vp_size := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(384, 240)
	var panel_w := minf(460.0, maxf(320.0, vp_size.x - 16.0))
	var panel_h := minf(270.0, maxf(210.0, vp_size.y - 12.0))
	var list_w := minf(185.0, maxf(132.0, panel_w * 0.40))

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(panel_w, panel_h)
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.09, 0.11, 0.16, 0.98), Color(0.95, 0.72, 0.28), 2, 8))
	center.add_child(panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 5)
	panel.add_child(main_vbox)

	# Header Row: Title + Completion Counters
	var header_row := HBoxContainer.new()
	main_vbox.add_child(header_row)

	var title := Label.new()
	title.text = "PALEODEX"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 10, Color(1.0, 0.90, 0.38))
	header_row.add_child(title)

	_counters_label = Label.new()
	_counters_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_counters_label, 7, Color(0.76, 0.88, 1.0))
	header_row.add_child(_counters_label)

	# Tab Bar: Basin Dex | National Dex | Fusion Dex
	var tab_row := HBoxContainer.new()
	tab_row.name = "DexTabBar"
	tab_row.add_theme_constant_override("separation", 4)
	main_vbox.add_child(tab_row)

	_tab_btns.clear()
	for i in range(TAB_LABELS.size()):
		var tb := _make_button(TAB_LABELS[i])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(set_tab.bind(i))
		tab_row.add_child(tb)
		_tab_btns.append(tb)

	# Body: Left Species List | Right Detail Preview
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 6)
	main_vbox.add_child(body_hbox)

	# Left Column
	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(list_w, 0)
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.07, 0.09, 0.13), Color(0.32, 0.38, 0.48), 1, 4))
	body_hbox.add_child(list_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	scroll.add_child(_list_box)

	# Right Column (Scrollable Detail Preview)
	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.07, 0.09, 0.13), Color(0.32, 0.38, 0.48), 1, 6))
	body_hbox.add_child(detail_panel)

	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_child(detail_scroll)

	var detail_vbox := VBoxContainer.new()
	detail_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_vbox.add_theme_constant_override("separation", 3)
	detail_scroll.add_child(detail_vbox)

	# Top detail row with BW2 creature sprite + title/status/types
	var top_detail_hbox := HBoxContainer.new()
	top_detail_hbox.add_theme_constant_override("separation", 6)
	detail_vbox.add_child(top_detail_hbox)

	var sprite_frame := PanelContainer.new()
	sprite_frame.add_theme_stylebox_override("panel", _make_box_style(Color(0.11, 0.14, 0.20), Color(0.42, 0.50, 0.62), 1, 2))
	top_detail_hbox.add_child(sprite_frame)

	_detail_sprite = TextureRect.new()
	_detail_sprite.custom_minimum_size = Vector2(40, 40)
	_detail_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_frame.add_child(_detail_sprite)

	var head_vbox := VBoxContainer.new()
	head_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_vbox.add_theme_constant_override("separation", 2)
	top_detail_hbox.add_child(head_vbox)

	_detail_title = Label.new()
	_style_label(_detail_title, 9, Color(1.0, 0.94, 0.45))
	head_vbox.add_child(_detail_title)

	_detail_status = Label.new()
	_style_label(_detail_status, 7, Color(0.55, 0.92, 0.85))
	head_vbox.add_child(_detail_status)

	_detail_types = Label.new()
	_style_label(_detail_types, 7, Color(0.80, 0.86, 0.96))
	head_vbox.add_child(_detail_types)

	_change_sprite_btn = _make_button("[S] CHANGE SPRITE")
	_change_sprite_btn.name = "DexChangeSpriteButton"
	_change_sprite_btn.pressed.connect(func() -> void: open_sprite_gallery())
	head_vbox.add_child(_change_sprite_btn)

	_detail_blurb = Label.new()
	_detail_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_detail_blurb, 7, Color(0.75, 0.80, 0.88))
	detail_vbox.add_child(_detail_blurb)

	_detail_evo = Label.new()
	_style_label(_detail_evo, 7, Color(0.95, 0.78, 0.40))
	detail_vbox.add_child(_detail_evo)

	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 2)
	detail_vbox.add_child(_stats_box)

	# Footer Close Button
	var close_btn := _make_button("CLOSE")
	close_btn.pressed.connect(func() -> void: closed.emit())
	main_vbox.add_child(close_btn)


func _refresh_tab_buttons() -> void:
	for i in range(_tab_btns.size()):
		var active := (i == _active_tab)
		var border := Color(0.95, 0.72, 0.28)
		if i == DexTab.NATIONAL:
			border = Color(0.24, 0.92, 1.0)
		elif i == DexTab.FUSION:
			border = Color(0.78, 0.48, 1.0)
		_tab_btns[i].add_theme_stylebox_override(
			"normal",
			_make_box_style(border.darkened(0.68) if active else Color(0.11, 0.14, 0.20), border if active else Color(0.36, 0.42, 0.52), 2 if active else 1, 2)
		)


func _get_active_catalog() -> Array[Dictionary]:
	if _active_tab == DexTab.NATIONAL:
		return GameState.get_national_paleodex_catalog()
	return GameState.PALEODEX_CATALOG


func _refresh_all() -> void:
	for child in _list_box.get_children():
		child.queue_free()

	if _active_tab == DexTab.FUSION:
		_refresh_fusion_dex_tab()
		return

	var catalog := _get_active_catalog()
	var total := catalog.size()
	var seen_cnt := 0
	var caught_cnt := 0
	var shiny_cnt := 0
	for spec in catalog:
		var e := GameState.get_paleodex_entry(str(spec["id"]))
		if bool(e["seen"]):
			seen_cnt += 1
		if bool(e["caught"]):
			caught_cnt += 1
		if bool(e["shiny"]):
			shiny_cnt += 1

	_counters_label.text = "SEEN %d/%d  CAUGHT %d/%d  ★ %d" % [
		seen_cnt, total, caught_cnt, total, shiny_cnt,
	]

	var first_btn: Button = null
	for spec in catalog:
		var sp_id := str(spec["id"])
		var dex_no := int(spec["dex_no"])
		var entry := GameState.get_paleodex_entry(sp_id)
		var is_seen := bool(entry["seen"])
		var is_caught := bool(entry["caught"])
		var is_shiny := bool(entry["shiny"])
		var is_ported := bool(spec.get("is_ported", false))

		var label_name := str(spec["name"]).to_upper() if is_seen else "???"
		var caught_mark := "● " if is_caught else "○ "
		var shiny_mark := " ★" if is_shiny else ""
		var prefix := "N#" if is_ported else "#"

		var btn := _make_button("%s%03d %s%s%s" % [prefix, dex_no, caught_mark, label_name, shiny_mark])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if is_shiny:
			btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
		elif not is_seen:
			btn.add_theme_color_override("font_color", Color(0.48, 0.52, 0.60))
		elif is_ported:
			btn.add_theme_color_override("font_color", Color(0.62, 0.94, 1.0))

		btn.pressed.connect(_select_species.bind(sp_id))
		_list_box.add_child(btn)

		if first_btn == null:
			first_btn = btn
		if _selected_id == "":
			_selected_id = sp_id

	if _selected_id != "":
		_select_species(_selected_id)
	if first_btn:
		first_btn.grab_focus()


func _refresh_fusion_dex_tab() -> void:
	var entries := GameState.get_fusion_dex_entries()
	var keys := entries.keys()
	keys.sort()
	_counters_label.text = "FUSIONS REGISTERED: %d" % keys.size()

	if keys.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No DNA Fusions recorded yet.\nVisit the Fuse Crucible or Distortion Zones!"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(empty_lbl, 7, Color(0.68, 0.74, 0.84))
		_list_box.add_child(empty_lbl)
		if _detail_sprite != null:
			_detail_sprite.texture = null
			_detail_sprite.material = null
		_detail_title.text = "FUSION DEX"
		_detail_status.text = "0 REGISTERED"
		_detail_types.text = "CUSTOM SPRITES: <head>.<body>.png"
		_detail_blurb.text = "Drop custom Infinite Fusion sprites into res://assets/ported_dex/sprites/fusions/ or rely on procedural palette-swap synthesis."
		_detail_evo.text = ""
		if is_instance_valid(_change_sprite_btn):
			_change_sprite_btn.disabled = true
		for child in _stats_box.get_children():
			child.queue_free()
		return

	var first_btn: Button = null
	for raw_k in keys:
		var fkey := str(raw_k)
		var fdata: Dictionary = entries[fkey] as Dictionary
		var h_id := str(fdata.get("head_id", ""))
		var b_id := str(fdata.get("body_id", ""))
		var is_shiny := bool(fdata.get("shiny", false))
		var has_custom := FusionSpriteBuilder.has_custom_fusion_sprite(h_id, b_id)
		var badge := "✦ " if has_custom else "◈ "
		var btn := _make_button("%s%s + %s%s" % [badge, h_id.to_upper(), b_id.to_upper(), " ★" if is_shiny else ""])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_select_fusion_entry.bind(fkey))
		_list_box.add_child(btn)
		if first_btn == null:
			first_btn = btn
		if _selected_id == "":
			_selected_id = fkey

	if _selected_id != "" and entries.has(_selected_id):
		_select_fusion_entry(_selected_id)
	elif not keys.is_empty():
		_select_fusion_entry(str(keys[0]))
	if first_btn:
		first_btn.grab_focus()


func _select_fusion_entry(fusion_key: String) -> void:
	_selected_id = fusion_key
	var entries := GameState.get_fusion_dex_entries()
	if not entries.has(fusion_key):
		return
	var fdata: Dictionary = entries[fusion_key] as Dictionary
	var h_id := str(fdata.get("head_id", ""))
	var b_id := str(fdata.get("body_id", ""))
	var is_shiny := bool(fdata.get("shiny", false))

	var preview_mon := PostgameEncounterManager.create_fused_creature(h_id, b_id, 75, is_shiny, false)
	preview_mon["selected_sprite_key"] = GameState.get_preferred_species_sprite(fusion_key)
	var vis := FusionSpriteBuilder.apply_creature_visual(_detail_sprite, preview_mon)
	var is_custom := bool(vis.get("is_custom_sprite", false))
	if is_instance_valid(_change_sprite_btn):
		_change_sprite_btn.disabled = false

	var h_dex := int(fdata.get("head_dex_id", PortedDexLoader.get_dex_id_for_species(h_id)))
	var b_dex := int(fdata.get("body_dex_id", PortedDexLoader.get_dex_id_for_species(b_id)))
	_detail_title.text = "%s × %s" % [h_id.to_upper(), b_id.to_upper()]
	_detail_status.text = "SPRITE: %s%s" % [
		"CUSTOM (%d.%d.png)" % [h_dex, b_dex] if is_custom else "PROCEDURAL SHADER",
		" | ★ SHINY" if is_shiny else "",
	]

	var type_strings := PackedStringArray()
	for t in preview_mon.get("types", []):
		type_strings.append(str(t).to_upper())
	_detail_types.text = "TYPE: %s" % " / ".join(type_strings)
	_detail_blurb.text = "Head: %s (#%d) | Body: %s (#%d). Spliced via Infinite Fusion DNA synthesis." % [
		h_id.capitalize(), h_dex, b_id.capitalize(), b_dex,
	]
	_detail_evo.text = "DNA HYBRID"

	for child in _stats_box.get_children():
		child.queue_free()
	var stats: Dictionary = preview_mon.get("base_stats", {}) as Dictionary
	var stat_order: Array = [
		["HP", "hp", Color(0.35, 0.88, 0.45)],
		["ATK", "atk", Color(0.95, 0.45, 0.35)],
		["DEF", "def", Color(0.95, 0.75, 0.30)],
		["SPA", "sp_atk", Color(0.45, 0.72, 1.0)],
		["SPD", "sp_def", Color(0.65, 0.55, 0.95)],
		["SPE", "spd", Color(0.35, 0.92, 0.85)],
	]
	for row_def in stat_order:
		var val := int(stats.get(str(row_def[1]), 0))
		_stats_box.add_child(_make_stat_bar(str(row_def[0]), val, row_def[2] as Color))


func _select_species(species_id: String) -> void:
	_selected_id = species_id

	var spec: Dictionary = {}
	for item in _get_active_catalog():
		if str(item["id"]) == species_id:
			spec = item
			break
	if spec.is_empty():
		return

	var entry := GameState.get_paleodex_entry(species_id)
	var is_seen := bool(entry["seen"])
	var is_caught := bool(entry["caught"])
	var is_shiny := bool(entry["shiny"])

	if _detail_sprite != null:
		var preview_dict := {
			"species_id": species_id,
			"is_fused": false,
			"is_shiny": is_shiny,
			"selected_sprite_key": GameState.get_preferred_species_sprite(species_id),
		}
		FusionSpriteBuilder.apply_creature_visual(_detail_sprite, preview_dict)
		if not is_seen:
			_detail_sprite.material = null
			_detail_sprite.modulate = Color(0.06, 0.08, 0.12, 0.95)
	if is_instance_valid(_change_sprite_btn):
		_change_sprite_btn.disabled = not is_seen

	for child in _stats_box.get_children():
		child.queue_free()

	if not is_seen:
		_detail_title.text = "#%03d  ???" % int(spec["dex_no"])
		_detail_status.text = "STATUS: UNDISCOVERED"
		_detail_types.text = "TYPE: ???"
		_detail_blurb.text = "Encounter this species in the wild to register its Paleodex entry."
		_detail_evo.text = ""
		return

	_detail_title.text = "#%03d  %s" % [int(spec["dex_no"]), str(spec["name"]).to_upper()]

	var badges: Array[String] = ["SEEN"]
	if is_caught:
		badges.append("CAUGHT")
	if is_shiny:
		badges.append("★ SHINY")
	_detail_status.text = " | ".join(badges)

	var raw_types: Array = spec.get("types", [])
	var type_strings := PackedStringArray()
	for t in raw_types:
		type_strings.append(str(t).to_upper())
	_detail_types.text = "TYPE: %s" % " / ".join(type_strings)
	_detail_blurb.text = str(spec.get("blurb", "")) if is_caught else "Catch this species to unlock full field notes and base stats."

	if GameState.SPECIES_EVOLUTIONS.has(species_id):
		var evo: Dictionary = GameState.SPECIES_EVOLUTIONS[species_id]
		var target_name := str(evo.get("display_name", "???")).to_upper() if is_caught else "???"
		_detail_evo.text = "EVOLVES AT LV.%d -> %s" % [int(evo["level"]), target_name]
	else:
		_detail_evo.text = "FINAL STAGE" if is_caught else ""

	# Base Stat Bars (shown when caught)
	if is_caught and spec.has("base_stats"):
		var stats: Dictionary = spec["base_stats"]
		var stat_order: Array = [
			["HP", "hp", Color(0.35, 0.88, 0.45)],
			["ATK", "atk", Color(0.95, 0.45, 0.35)],
			["DEF", "def", Color(0.95, 0.75, 0.30)],
			["SPA", "sp_atk", Color(0.45, 0.72, 1.0)],
			["SPD", "sp_def", Color(0.65, 0.55, 0.95)],
			["SPE", "spd", Color(0.35, 0.92, 0.85)],
		]
		for row_def in stat_order:
			var val := int(stats.get(str(row_def[1]), 0))
			_stats_box.add_child(_make_stat_bar(str(row_def[0]), val, row_def[2] as Color))


func open_sprite_gallery() -> SpriteGalleryStrip:
	if is_instance_valid(_active_gallery) or _selected_id.is_empty():
		return _active_gallery

	var target_key := _selected_id.strip_edges().to_lower()
	var preview_creature: Dictionary = {}
	var title_str := ""
	if _active_tab == DexTab.FUSION:
		var entries := GameState.get_fusion_dex_entries()
		if not entries.has(target_key):
			return null
		var fdata: Dictionary = entries[target_key] as Dictionary
		var h_id := str(fdata.get("head_id", ""))
		var b_id := str(fdata.get("body_id", ""))
		preview_creature = {
			"is_fused": true,
			"head_species_id": h_id,
			"body_species_id": b_id,
			"head_id": h_id,
			"body_id": b_id,
			"is_shiny": bool(fdata.get("shiny", false)),
			"selected_sprite_key": GameState.get_preferred_species_sprite(target_key),
		}
		title_str = "DEFAULT SPRITE — %s × %s" % [h_id.to_upper(), b_id.to_upper()]
	else:
		var entry := GameState.get_paleodex_entry(target_key)
		if not bool(entry.get("seen", false)):
			return null
		preview_creature = {
			"species_id": target_key,
			"is_fused": false,
			"is_shiny": bool(entry.get("shiny", false)),
			"selected_sprite_key": GameState.get_preferred_species_sprite(target_key),
		}
		title_str = "DEFAULT SPRITE — %s" % target_key.to_upper()

	var strip := SpriteGalleryStrip.new()
	strip.setup(preview_creature, true, title_str, _font)
	strip.sprite_selected.connect(func(sprite_key: String, _opt: Dictionary, _as_def: bool) -> void:
		GameState.set_preferred_species_sprite(target_key, sprite_key, false)
		if _active_tab == DexTab.FUSION:
			_select_fusion_entry(target_key)
		else:
			_select_species(target_key)
		preferred_sprite_selected.emit(target_key, sprite_key)
	)
	strip.closed.connect(func() -> void:
		if _active_gallery == strip:
			_active_gallery = null
	)
	_active_gallery = strip
	add_child(strip)
	return strip


func _make_stat_bar(stat_label: String, value: int, fill_color: Color) -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 5)

	var lbl := Label.new()
	lbl.text = "%-3s %3d" % [stat_label, value]
	lbl.custom_minimum_size = Vector2(46, 0)
	_style_label(lbl, 7, Color(0.85, 0.90, 0.98))
	hbox.add_child(lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 150
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(60, 7)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.17, 0.24)
	bg.anti_aliasing = false
	bar.add_theme_stylebox_override("background", bg)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.anti_aliasing = false
	bar.add_theme_stylebox_override("fill", fill)

	hbox.add_child(bar)
	return hbox


func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font:
		btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.14, 0.17, 0.24), Color(0.45, 0.50, 0.60), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.20, 0.25, 0.36), Color(0.95, 0.72, 0.28), 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(Color(0.20, 0.25, 0.36), Color(0.95, 0.72, 0.28), 1, 3))
	return btn


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.anti_aliasing = false
	style.set_border_width_all(border_w)
	style.set_content_margin_all(pad)
	return style


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if _font:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
