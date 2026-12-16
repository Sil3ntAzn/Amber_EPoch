class_name WorldMapPopup
extends CanvasLayer

## Gen 5 (Black 2 & White 2) Paleo-Tech Interactive World Map & Conduit-Rail Fast Travel.
## Procedurally renders the counter-clockwise Mesozoic regional loop, era terrain zones,
## amber-conduit skybridges, fog-of-war discovery, player radar beacon, Apex Trial emblems,
## active story objective reticle, and Legendary Fossil stars.
## Supports directional arrow/D-pad snapping, Q/E Era filtering, mouse hover/click,
## and inline Conduit Warp fast-travel confirmation.

signal zone_selected(zone_id: String)
signal era_filter_changed(era_name: String)
signal region_changed(region_id: String)
signal fast_travel_initiated(zone_id: String, scene_path: String, spawn_id: String)
signal closed

const ERA_FILTERS: Array[String] = ["ALL", "TRIASSIC", "JURASSIC", "CRETACEOUS"]
const REGION_IDS: Array[String] = ["mesozoic_basin", "fusion_region"]

const ERA_COLORS: Dictionary = {
	"Triassic":   Color(1.0, 0.46, 0.18),
	"Jurassic":   Color(0.28, 0.92, 0.48),
	"Cretaceous": Color(0.20, 0.88, 1.0),
	"Endgame":    Color(1.0, 0.84, 0.28),
	"Post-Game":  Color(0.76, 0.48, 1.0),
}

@export var map_backdrop_texture: Texture2D
@export var perform_scene_change: bool = true
@export var pixel_font: Font

var _active_region_id: String = "mesozoic_basin"
var _selected_zone_id: String = "basalt_haven"
var _era_filter_idx: int = 0
var _confirm_open: bool = false
var _is_warping: bool = false

var _region_btns: Dictionary = {}
var _era_btns: Array[Button] = []
var _atlas_canvas: _HoloAtlasCanvas = null
var _zone_name_lbl: Label = null
var _era_pill: PanelContainer = null
var _era_pill_lbl: Label = null
var _desc_lbl: Label = null
var _facilities_row: HFlowContainer = null
var _trial_card: PanelContainer = null
var _trial_lbl: Label = null
var _outbreak_card: PanelContainer = null
var _outbreak_lbl: Label = null
var _objective_card: PanelContainer = null
var _objective_lbl: Label = null
var _warp_btn: Button = null
var _close_btn: Button = null

var _confirm_panel: PanelContainer = null
var _confirm_title_lbl: Label = null
var _confirm_yes_btn: Button = null
var _confirm_no_btn: Button = null
var _warp_flash_rect: ColorRect = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_selected_zone_id = GameState.current_zone_id
	if GameState.get_world_map_node(_selected_zone_id).is_empty():
		_selected_zone_id = "basalt_haven"
	_active_region_id = GameState.get_zone_region_id(_selected_zone_id)
	if _active_region_id == "fusion_region" and not GameState.is_fusion_region_unlocked():
		_active_region_id = "mesozoic_basin"
		_selected_zone_id = "basalt_haven"
	_build_ui()
	_refresh_region_pills()
	_refresh_sidebar()
	_refresh_era_pills()
	if is_instance_valid(_warp_btn) and not _warp_btn.disabled:
		_warp_btn.grab_focus()
	elif is_instance_valid(_close_btn):
		_close_btn.grab_focus()


func get_active_region_id() -> String:
	return _active_region_id


func get_visible_region_nodes() -> Array[Dictionary]:
	return GameState.get_world_map_nodes_for_region(_active_region_id)


func set_active_region(region_id: String, play_sfx: bool = true) -> bool:
	if _confirm_open or _is_warping:
		return false
	var clean_reg := region_id.strip_edges().to_lower()
	if not REGION_IDS.has(clean_reg):
		return false
	if clean_reg == "fusion_region" and not GameState.is_fusion_region_unlocked():
		if play_sfx:
			BattleSFX.play_cue("cancel", self)
		return false
	if clean_reg == _active_region_id:
		return true

	_active_region_id = clean_reg
	if _active_region_id == "fusion_region":
		_era_filter_idx = 0
	var reg_nodes := get_visible_region_nodes()
	if GameState.get_zone_region_id(_selected_zone_id) != _active_region_id and not reg_nodes.is_empty():
		_selected_zone_id = str(reg_nodes[0]["zone_id"])

	if play_sfx:
		BattleSFX.play_cue("confirm", self)
	_refresh_region_pills()
	_refresh_era_pills()
	_refresh_sidebar()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	region_changed.emit(_active_region_id)
	zone_selected.emit(_selected_zone_id)
	return true


func toggle_region() -> bool:
	var next_reg := "fusion_region" if _active_region_id == "mesozoic_basin" else "mesozoic_basin"
	return set_active_region(next_reg, true)


func get_selected_zone_id() -> String:
	return _selected_zone_id


func get_active_era_filter() -> String:
	return ERA_FILTERS[clampi(_era_filter_idx, 0, ERA_FILTERS.size() - 1)]


func is_warp_confirm_open() -> bool:
	return _confirm_open


func select_zone(zone_id: String, play_sfx: bool = true) -> void:
	if _confirm_open or _is_warping:
		return
	var node := GameState.get_world_map_node(zone_id)
	if node.is_empty():
		return
	var target_reg := str(node.get("region_id", "mesozoic_basin"))
	if target_reg != _active_region_id:
		if target_reg == "fusion_region" and not GameState.is_fusion_region_unlocked():
			return
		_active_region_id = target_reg
		_refresh_region_pills()
		region_changed.emit(_active_region_id)
	var clean_id := str(node["zone_id"])
	if clean_id == _selected_zone_id:
		return
	_selected_zone_id = clean_id
	if play_sfx:
		BattleSFX.play_cue("confirm", self)
	_refresh_sidebar()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	zone_selected.emit(_selected_zone_id)


func select_nearest_in_direction(dir: Vector2) -> String:
	if _confirm_open or _is_warping or dir.length_squared() <= 0.01:
		return _selected_zone_id
	var cur := GameState.get_world_map_node(_selected_zone_id)
	if cur.is_empty():
		return _selected_zone_id
	var cur_pos: Vector2 = cur["map_pos"] as Vector2
	var norm_dir := dir.normalized()

	var best_id := ""
	var best_score := INF
	for node in get_visible_region_nodes():
		var nid := str(node["zone_id"])
		if nid == _selected_zone_id:
			continue
		var delta_vec: Vector2 = (node["map_pos"] as Vector2) - cur_pos
		var dist := delta_vec.length()
		if dist <= 0.001:
			continue
		var dot := delta_vec.normalized().dot(norm_dir)
		if dot < 0.25:
			continue
		var score := dist / pow(dot, 1.8)
		if score < best_score:
			best_score = score
			best_id = nid

	if not best_id.is_empty():
		select_zone(best_id, true)
	return _selected_zone_id


func cycle_era_filter(delta_idx: int) -> void:
	if _confirm_open or _is_warping:
		return
	set_era_filter_index(posmod(_era_filter_idx + delta_idx, ERA_FILTERS.size()))


func set_era_filter_index(idx: int) -> void:
	_era_filter_idx = clampi(idx, 0, ERA_FILTERS.size() - 1)
	_refresh_era_pills()
	if is_instance_valid(_atlas_canvas):
		_atlas_canvas.queue_redraw()
	BattleSFX.play_cue("confirm", self)
	era_filter_changed.emit(get_active_era_filter())


func open_warp_confirmation() -> void:
	if _confirm_open or _is_warping or not GameState.can_fast_travel_to(_selected_zone_id):
		return
	_confirm_open = true
	var node := GameState.get_world_map_node(_selected_zone_id)
	_confirm_title_lbl.text = "CONDUIT WARP TO %s?" % str(node.get("display_name", _selected_zone_id)).to_upper()
	_confirm_panel.visible = true
	BattleSFX.play_cue("parry", self)
	if is_instance_valid(_confirm_yes_btn):
		_confirm_yes_btn.grab_focus()


func cancel_warp_confirmation() -> void:
	if not _confirm_open:
		return
	_confirm_open = false
	_confirm_panel.visible = false
	BattleSFX.play_cue("cancel", self)
	if is_instance_valid(_warp_btn):
		_warp_btn.grab_focus()


func execute_fast_travel() -> void:
	if _is_warping or not GameState.can_fast_travel_to(_selected_zone_id):
		return
	_is_warping = true
	_confirm_open = false
	_confirm_panel.visible = false

	var node := GameState.get_world_map_node(_selected_zone_id)
	var scene_path := str(node.get("scene_path", "res://scenes/overworld/basalt_haven.tscn"))
	var spawn_id := str(node.get("fast_travel_spawn_id", ""))

	GameState.mark_zone_visited(_selected_zone_id, true, false)
	BattleSFX.play_cue("door_slide", self)
	BattleSFX.play_cue("evolve", self)

	# Cyan/Amber Conduit-Rail Warp Flash
	_warp_flash_rect.color = Color(0.28, 0.94, 1.0, 0.0)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_warp_flash_rect, "color:a", 0.88, 0.16).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_warp_flash_rect, "color", Color(1.0, 0.88, 0.45, 0.95), 0.12)
	await tw.finished

	fast_travel_initiated.emit(_selected_zone_id, scene_path, spawn_id)

	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false

	if perform_scene_change and not scene_path.is_empty():
		closed.emit()
		GameState.call_deferred("transition_to_scene", scene_path, spawn_id, 0.22)
		queue_free()
	else:
		GameState.pending_warp_spawn_id = spawn_id
		_is_warping = false


func close() -> void:
	if _is_warping:
		return
	BattleSFX.play_cue("cancel", self)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _is_warping:
		return
	if _confirm_open:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			cancel_warp_confirmation()
		return

	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		select_nearest_in_direction(Vector2.LEFT)
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		select_nearest_in_direction(Vector2.RIGHT)
	elif event.is_action_pressed("ui_up"):
		get_viewport().set_input_as_handled()
		select_nearest_in_direction(Vector2.UP)
	elif event.is_action_pressed("ui_down"):
		get_viewport().set_input_as_handled()
		select_nearest_in_direction(Vector2.DOWN)
	elif event.is_action_pressed("ui_accept"):
		if GameState.can_fast_travel_to(_selected_zone_id):
			get_viewport().set_input_as_handled()
			open_warp_confirmation()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_Q:
				get_viewport().set_input_as_handled()
				cycle_era_filter(-1)
			elif k.keycode == KEY_E:
				get_viewport().set_input_as_handled()
				cycle_era_filter(1)
			elif k.keycode == KEY_TAB:
				get_viewport().set_input_as_handled()
				toggle_region()
			elif k.keycode == KEY_M:
				get_viewport().set_input_as_handled()
				close()


func _is_zone_revealed(zone_id: String) -> bool:
	if GameState.is_zone_visited(zone_id):
		return true
	var obj := GameState.get_active_story_marker()
	return str(obj.get("zone_id", "")) == zone_id


func _refresh_region_pills() -> void:
	var fusion_unlocked := GameState.is_fusion_region_unlocked()
	for reg_id in _region_btns.keys():
		var btn: Button = _region_btns[reg_id] as Button
		if not is_instance_valid(btn):
			continue
		var is_active := (str(reg_id) == _active_region_id)
		var is_locked := (str(reg_id) == "fusion_region" and not fusion_unlocked)
		btn.disabled = is_locked
		if str(reg_id) == "fusion_region":
			btn.text = "✦ FUSION ARCHIPELAGO [TAB]" if fusion_unlocked else "🔒 FUSION REGION (POST-GAME)"
		else:
			btn.text = "◈ MESOZOIC BASIN"
		var border := Color(0.76, 0.48, 1.0) if str(reg_id) == "fusion_region" else Color(0.18, 0.92, 1.0)
		if is_locked:
			border = Color(0.38, 0.42, 0.50)
		btn.add_theme_stylebox_override(
			"normal",
			_make_style(border.darkened(0.68) if is_active else Color(0.08, 0.11, 0.18), border if is_active else Color(0.30, 0.38, 0.50), 2 if is_active else 1, 2)
		)


func _refresh_era_pills() -> void:
	for i in range(_era_btns.size()):
		var active := (i == _era_filter_idx)
		var border := Color(0.18, 0.92, 1.0)
		if i == 1:
			border = ERA_COLORS["Triassic"] as Color
		elif i == 2:
			border = ERA_COLORS["Jurassic"] as Color
		elif i == 3:
			border = ERA_COLORS["Cretaceous"] as Color
		_era_btns[i].add_theme_stylebox_override(
			"normal",
			_make_style(border.darkened(0.70) if active else Color(0.10, 0.14, 0.21), border if active else Color(0.32, 0.40, 0.52), 2 if active else 1, 2)
		)


func _refresh_sidebar() -> void:
	var node := GameState.get_world_map_node(_selected_zone_id)
	if node.is_empty():
		return

	var revealed := _is_zone_revealed(_selected_zone_id)
	var era_str := str(node.get("era", "Triassic"))
	var era_col: Color = ERA_COLORS.get(era_str, Color(0.18, 0.92, 1.0)) as Color

	_zone_name_lbl.text = str(node["display_name"]).to_upper() if revealed else "??? — UNEXPLORED"
	_zone_name_lbl.add_theme_color_override("font_color", era_col.lightened(0.24) if revealed else Color(0.56, 0.62, 0.72))
	_era_pill_lbl.text = " %s " % era_str.to_upper()
	_era_pill.add_theme_stylebox_override("panel", _make_style(era_col.darkened(0.68), era_col, 1, 1))
	_desc_lbl.text = str(node.get("description", "")) if revealed else "Travel here via routes or amber skybridges to chart this sector."

	# Facility chips
	for child in _facilities_row.get_children():
		child.queue_free()
	if revealed:
		var facs: Array = node.get("facilities", []) as Array
		for f_tag in facs:
			var chip := PanelContainer.new()
			chip.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.15, 0.24), Color(0.35, 0.74, 0.92), 1, 2))
			var c_lbl := Label.new()
			c_lbl.text = str(f_tag)
			_style_label(c_lbl, 6, Color(0.84, 0.96, 1.0))
			chip.add_child(c_lbl)
			_facilities_row.add_child(chip)

	# Apex Trial Status
	var trial_id := str(node.get("linked_trial_id", ""))
	if revealed and not trial_id.is_empty():
		var t_meta := GameState.get_trial_data(trial_id)
		var cleared := GameState.is_trial_cleared(trial_id)
		var w_name := str(t_meta.get("warden_name", "Apex Warden")).to_upper()
		var t_col: Color = t_meta.get("emblem_color", Color(1.0, 0.78, 0.24)) as Color
		_trial_card.visible = true
		_trial_card.add_theme_stylebox_override("panel", _make_style(t_col.darkened(0.78), t_col if cleared else Color(0.50, 0.56, 0.68), 1, 3))
		_trial_lbl.text = "%s\n%s" % [w_name, "★ CLEARED" if cleared else "⚔ CHALLENGE AVAILABLE"]
		_trial_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.46) if cleared else Color(0.86, 0.92, 1.0))
	else:
		_trial_card.visible = false

	# Temporal Rift Outbreak Banner (Mesozoic Basin ported outbreaks)
	var outbreak := GameState.get_outbreak_for_zone(_selected_zone_id)
	if not outbreak.is_empty():
		var sp_name := str(outbreak.get("display_name", str(outbreak.get("species_id", "???")).capitalize())).to_upper()
		var lo := int(outbreak.get("min_lvl", 65))
		var hi := int(outbreak.get("max_lvl", 75))
		_outbreak_card.visible = true
		_outbreak_lbl.text = "✦ RIFT OUTBREAK\n%s (Lv.%d-%d)" % [sp_name, lo, hi]
	else:
		_outbreak_card.visible = false

	# Active Story Objective Banner
	var obj := GameState.get_active_story_marker()
	if str(obj.get("zone_id", "")) == _selected_zone_id:
		_objective_card.visible = true
		_objective_lbl.text = "★ %s\n%s" % [str(obj["title"]), str(obj["detail"])]
	else:
		_objective_card.visible = false

	# Conduit Warp Button
	var can_warp := GameState.can_fast_travel_to(_selected_zone_id)
	_warp_btn.disabled = not can_warp
	if can_warp:
		_warp_btn.text = "⚡ CONDUIT WARP"
	elif not bool(node.get("can_fast_travel", false)):
		_warp_btn.text = "WILD SECTOR (NO RAIL)"
	elif not GameState.is_zone_visited(_selected_zone_id):
		_warp_btn.text = "UNVISITED"
	else:
		_warp_btn.text = "WARP LOCKED"


func _build_ui() -> void:
	var root := Control.new()
	root.name = "MapRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	root.add_child(margin)

	var frame := PanelContainer.new()
	frame.name = "HoloAtlasFrame"
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.13, 0.98), Color(0.18, 0.92, 1.0), 2, 5))
	margin.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	frame.add_child(vbox)

	# Top Header + Q/E Era Filter Pills
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 3)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "HOLO-ATLAS"
	title.custom_minimum_size = Vector2(68.0, 0.0)
	_style_label(title, 8, Color(1.0, 0.88, 0.38))
	header.add_child(title)

	_era_btns.clear()
	for i in range(ERA_FILTERS.size()):
		var eb := _make_button(ERA_FILTERS[i])
		eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eb.custom_minimum_size = Vector2(0.0, 15.0)
		eb.pressed.connect(set_era_filter_index.bind(i))
		header.add_child(eb)
		_era_btns.append(eb)

	_close_btn = _make_button("CLOSE")
	_close_btn.custom_minimum_size = Vector2(46.0, 15.0)
	_close_btn.pressed.connect(close)
	header.add_child(_close_btn)

	# Post-Game Dual-Region Switcher Bar (Mesozoic Basin <-> Fusion Archipelago [TAB])
	var region_bar := HBoxContainer.new()
	region_bar.name = "RegionSwitcherBar"
	region_bar.add_theme_constant_override("separation", 4)
	vbox.add_child(region_bar)

	_region_btns.clear()
	for reg_id in REGION_IDS:
		var rb := _make_button(reg_id.to_upper())
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.custom_minimum_size = Vector2(0.0, 14.0)
		rb.pressed.connect(set_active_region.bind(reg_id, true))
		region_bar.add_child(rb)
		_region_btns[reg_id] = rb

	# Main Split: Interactive Map Canvas (left) + Telemetry Sidebar (right)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 5)
	vbox.add_child(split)

	var map_panel := PanelContainer.new()
	map_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_panel.add_theme_stylebox_override("panel", _make_style(Color(0.03, 0.05, 0.09), Color(0.26, 0.56, 0.72), 1, 2))
	split.add_child(map_panel)

	_atlas_canvas = _HoloAtlasCanvas.new()
	_atlas_canvas.name = "HoloAtlasCanvas"
	_atlas_canvas.owner_popup = self
	_atlas_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_atlas_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_panel.add_child(_atlas_canvas)

	# Right Info Sidebar
	var side_panel := PanelContainer.new()
	side_panel.name = "ZoneSidebar"
	side_panel.custom_minimum_size = Vector2(134.0, 0.0)
	side_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.15), Color(0.32, 0.52, 0.68), 1, 4))
	split.add_child(side_panel)

	var side_v := VBoxContainer.new()
	side_v.add_theme_constant_override("separation", 3)
	side_panel.add_child(side_v)

	_zone_name_lbl = Label.new()
	_zone_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_zone_name_lbl, 8, Color(1.0, 0.90, 0.44))
	side_v.add_child(_zone_name_lbl)

	_era_pill = PanelContainer.new()
	_era_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_era_pill_lbl = Label.new()
	_style_label(_era_pill_lbl, 6, Color.WHITE)
	_era_pill.add_child(_era_pill_lbl)
	side_v.add_child(_era_pill)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_desc_lbl, 6, Color(0.84, 0.92, 0.98))
	side_v.add_child(_desc_lbl)

	_facilities_row = HFlowContainer.new()
	_facilities_row.add_theme_constant_override("h_separation", 2)
	_facilities_row.add_theme_constant_override("v_separation", 2)
	side_v.add_child(_facilities_row)

	_trial_card = PanelContainer.new()
	_trial_card.visible = false
	_trial_lbl = Label.new()
	_trial_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_trial_lbl, 6, Color(1.0, 0.92, 0.46))
	_trial_card.add_child(_trial_lbl)
	side_v.add_child(_trial_card)

	_outbreak_card = PanelContainer.new()
	_outbreak_card.name = "OutbreakCard"
	_outbreak_card.visible = false
	_outbreak_card.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.18, 0.24), Color(0.20, 0.96, 1.0), 1, 3))
	_outbreak_lbl = Label.new()
	_outbreak_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_outbreak_lbl, 6, Color(0.62, 0.98, 1.0))
	_outbreak_card.add_child(_outbreak_lbl)
	side_v.add_child(_outbreak_card)

	_objective_card = PanelContainer.new()
	_objective_card.visible = false
	_objective_card.add_theme_stylebox_override("panel", _make_style(Color(0.20, 0.14, 0.05), Color(1.0, 0.76, 0.22), 1, 3))
	_objective_lbl = Label.new()
	_objective_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_objective_lbl, 6, Color(1.0, 0.92, 0.54))
	_objective_card.add_child(_objective_lbl)
	side_v.add_child(_objective_card)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_v.add_child(spacer)

	_warp_btn = _make_button("⚡ CONDUIT WARP")
	_warp_btn.custom_minimum_size = Vector2(0.0, 19.0)
	_warp_btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.22, 0.30), Color(0.18, 0.92, 1.0), 1, 2))
	_warp_btn.pressed.connect(open_warp_confirmation)
	side_v.add_child(_warp_btn)

	# Inline Conduit Warp Confirmation Modal
	_confirm_panel = PanelContainer.new()
	_confirm_panel.name = "WarpConfirmPanel"
	_confirm_panel.visible = false
	_confirm_panel.z_index = 25
	_confirm_panel.position = Vector2(72.0, 82.0)
	_confirm_panel.size = Vector2(240.0, 72.0)
	_confirm_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.10, 0.17, 0.99), Color(0.20, 0.94, 1.0), 2, 7))
	root.add_child(_confirm_panel)

	var c_v := VBoxContainer.new()
	c_v.add_theme_constant_override("separation", 6)
	_confirm_panel.add_child(c_v)

	_confirm_title_lbl = Label.new()
	_confirm_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_confirm_title_lbl, 8, Color(1.0, 0.90, 0.44))
	c_v.add_child(_confirm_title_lbl)

	var c_row := HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 8)
	c_v.add_child(c_row)

	_confirm_yes_btn = _make_button("YES — WARP!")
	_confirm_yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_yes_btn.custom_minimum_size = Vector2(0.0, 18.0)
	_confirm_yes_btn.pressed.connect(execute_fast_travel)
	c_row.add_child(_confirm_yes_btn)

	_confirm_no_btn = _make_button("NO")
	_confirm_no_btn.custom_minimum_size = Vector2(58.0, 18.0)
	_confirm_no_btn.pressed.connect(cancel_warp_confirmation)
	c_row.add_child(_confirm_no_btn)

	# Fullscreen Conduit-Rail Warp Flash Overlay
	_warp_flash_rect = ColorRect.new()
	_warp_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warp_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warp_flash_rect.color = Color(0.24, 0.94, 1.0, 0.0)
	_warp_flash_rect.z_index = 40
	root.add_child(_warp_flash_rect)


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


# ==============================================================================
# Procedural BW2 Paleo-Tech Holo-Atlas Map Canvas
# ==============================================================================

class _HoloAtlasCanvas extends Control:
	var owner_popup: WorldMapPopup = null
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if owner_popup == null or owner_popup.is_warp_confirm_open():
			return
		if event is InputEventMouseMotion:
			var hit := _find_node_at_pos((event as InputEventMouseMotion).position)
			if not hit.is_empty():
				owner_popup.select_zone(hit, false)
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				var hit := _find_node_at_pos(mb.position)
				if not hit.is_empty():
					if hit == owner_popup.get_selected_zone_id() and GameState.can_fast_travel_to(hit):
						owner_popup.open_warp_confirmation()
					else:
						owner_popup.select_zone(hit, true)

	func _node_screen_pos(norm_pos: Vector2) -> Vector2:
		return Vector2(
			lerpf(16.0, maxf(24.0, size.x - 16.0), norm_pos.x),
			lerpf(16.0, maxf(24.0, size.y - 16.0), norm_pos.y)
		)

	func _find_node_at_pos(local_pos: Vector2) -> String:
		if owner_popup == null:
			return ""
		var best := ""
		var best_d := 16.0
		for node in owner_popup.get_visible_region_nodes():
			var p := _node_screen_pos(node["map_pos"] as Vector2)
			var d := p.distance_to(local_pos)
			if d < best_d:
				best_d = d
				best = str(node["zone_id"])
		return best

	func _draw() -> void:
		if owner_popup == null:
			return
		var w := size.x
		var h := size.y
		var pulse := 0.62 + 0.38 * sin(_t * 4.2)
		var era_filter := owner_popup.get_active_era_filter()
		var region_id := owner_popup.get_active_region_id()
		var region_nodes := owner_popup.get_visible_region_nodes()

		# Optional custom map art backdrop, else procedural Regional terrain sectors + grid
		if owner_popup.map_backdrop_texture != null and region_id == "mesozoic_basin":
			draw_texture_rect(owner_popup.map_backdrop_texture, Rect2(Vector2.ZERO, size), false)
		elif region_id == "fusion_region":
			# Deep Storm-Sea Archipelago Ocean Backdrop
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.06, 0.14, 0.92))
			# Southwest Harbour Island (Splice Port & Prism Shoreline)
			draw_colored_polygon(PackedVector2Array([
				Vector2(w * 0.08, h * 0.66), Vector2(w * 0.56, h * 0.70),
				Vector2(w * 0.52, h * 0.94), Vector2(w * 0.10, h * 0.92),
			]), Color(0.10, 0.24, 0.34, 0.55))
			# East Glacial / Storm Ruins Ridge
			draw_colored_polygon(PackedVector2Array([
				Vector2(w * 0.66, h * 0.26), Vector2(w * 0.94, h * 0.30),
				Vector2(w * 0.92, h * 0.82), Vector2(w * 0.64, h * 0.78),
			]), Color(0.16, 0.18, 0.36, 0.55))
			# Northwest Helix Atoll & Northern Volcanic Caldera Arch
			draw_colored_polygon(PackedVector2Array([
				Vector2(w * 0.12, h * 0.28), Vector2(w * 0.42, h * 0.12),
				Vector2(w * 0.74, h * 0.10), Vector2(w * 0.68, h * 0.30),
				Vector2(w * 0.34, h * 0.54), Vector2(w * 0.12, h * 0.52),
			]), Color(0.24, 0.12, 0.28, 0.52))
			# Central Distortion Spire Crater Ring
			draw_arc(Vector2(w * 0.46, h * 0.46), minf(w, h) * 0.12, 0.0, TAU, 24, Color(0.76, 0.42, 1.0, 0.45 * pulse), 2.0)

			# Crisp purple/cyan archipelago coordinate grid lines
			for gx in range(16, int(w), 24):
				draw_line(Vector2(float(gx), 0.0), Vector2(float(gx), h), Color(0.68, 0.44, 1.0, 0.08), 1.0)
			for gy in range(16, int(h), 24):
				draw_line(Vector2(0.0, float(gy)), Vector2(w, float(gy)), Color(0.68, 0.44, 1.0, 0.08), 1.0)
		else:
			# Era-tinted procedural regional landmass zones
			# Triassic Volcanic Ember (South)
			draw_colored_polygon(PackedVector2Array([
				Vector2(w * 0.06, h * 0.62), Vector2(w * 0.90, h * 0.62),
				Vector2(w * 0.94, h * 0.94), Vector2(w * 0.06, h * 0.94),
			]), Color(0.28, 0.12, 0.08, 0.34 if (era_filter == "ALL" or era_filter == "TRIASSIC") else 0.10))
			# Jurassic Canopy Emerald (East/North-East)
			draw_colored_polygon(PackedVector2Array([
				Vector2(w * 0.56, h * 0.08), Vector2(w * 0.94, h * 0.14),
				Vector2(w * 0.94, h * 0.60), Vector2(w * 0.58, h * 0.56),
			]), Color(0.08, 0.24, 0.14, 0.34 if (era_filter == "ALL" or era_filter == "JURASSIC") else 0.10))
			# Cretaceous Storm Slate (North-West / Center Spire)
			draw_colored_polygon(PackedVector2Array([
				Vector2(w * 0.06, h * 0.06), Vector2(w * 0.54, h * 0.08),
				Vector2(w * 0.60, h * 0.60), Vector2(w * 0.06, h * 0.58),
			]), Color(0.08, 0.18, 0.28, 0.34 if (era_filter == "ALL" or era_filter == "CRETACEOUS") else 0.10))

			# Crisp coordinate grid lines
			for gx in range(16, int(w), 24):
				draw_line(Vector2(float(gx), 0.0), Vector2(float(gx), h), Color(0.18, 0.90, 0.98, 0.07), 1.0)
			for gy in range(16, int(h), 24):
				draw_line(Vector2(0.0, float(gy)), Vector2(w, float(gy)), Color(0.18, 0.90, 0.98, 0.07), 1.0)

		# 1. Draw connecting routes & glowing amber-conduit skybridges (active region only)
		var drawn_edges: Dictionary = {}
		for node in region_nodes:
			var a_id := str(node["zone_id"])
			var a_pos := _node_screen_pos(node["map_pos"] as Vector2)
			var skybridges: Array = node.get("skybridge_ids", []) as Array
			for raw_b in node.get("connected_ids", []):
				var b_id := str(raw_b)
				var edge_key := (a_id + ":" + b_id) if a_id < b_id else (b_id + ":" + a_id)
				if drawn_edges.has(edge_key):
					continue
				drawn_edges[edge_key] = true
				var b_node := GameState.get_world_map_node(b_id)
				if b_node.is_empty() or str(b_node.get("region_id", "mesozoic_basin")) != region_id:
					continue
				var b_pos := _node_screen_pos(b_node["map_pos"] as Vector2)
				if skybridges.has(b_id):
					# Thicker glowing amber-conduit skybridge
					var glow_col := Color(0.76, 0.44, 1.0, 0.40 * pulse) if region_id == "fusion_region" else Color(1.0, 0.64, 0.16, 0.35 * pulse)
					var core_col := Color(0.46, 0.96, 1.0, 0.92) if region_id == "fusion_region" else Color(1.0, 0.84, 0.32, 0.92)
					draw_line(a_pos, b_pos, glow_col, 5.0)
					draw_line(a_pos, b_pos, core_col, 2.0)
				else:
					draw_dashed_line(a_pos, b_pos, Color(0.24, 0.84, 0.98, 0.55), 1.5, 4.0)

		# 2. Draw regional nodes + live status overlays
		var active_obj := GameState.get_active_story_marker()
		var obj_zone := str(active_obj.get("zone_id", ""))
		var cur_zone := GameState.current_zone_id
		var sel_zone := owner_popup.get_selected_zone_id()

		for node in region_nodes:
			var nid := str(node["zone_id"])
			var pos := _node_screen_pos(node["map_pos"] as Vector2)
			var era_str := str(node.get("era", "Triassic"))
			var era_col: Color = WorldMapPopup.ERA_COLORS.get(era_str, Color(0.20, 0.90, 1.0)) as Color
			var visited := GameState.is_zone_visited(nid)
			var matches_filter := (region_id == "fusion_region" or era_filter == "ALL" or era_str.to_upper() == era_filter)
			var alpha := 1.0 if matches_filter else 0.25

			var is_hub := bool(node.get("can_fast_travel", false))
			var radius := 6.5 if is_hub else 4.5
			var fill_col := era_col if visited else Color(0.20, 0.24, 0.32)
			fill_col.a = alpha

			# Hub hexagon or wild-sector circle
			if is_hub:
				var hex := PackedVector2Array()
				for i in range(6):
					var ang := float(i) * (TAU / 6.0)
					hex.append(pos + Vector2(cos(ang), sin(ang)) * radius)
				draw_colored_polygon(hex, fill_col.darkened(0.25))
				draw_polyline(hex + PackedVector2Array([hex[0]]), Color(era_col.r, era_col.g, era_col.b, alpha), 1.5)
			else:
				draw_circle(pos, radius, fill_col)
				draw_arc(pos, radius, 0.0, TAU, 16, Color(era_col.r, era_col.g, era_col.b, alpha), 1.0)

			# Apex Trial Emblem Badge (top-right offset)
			var trial_id := str(node.get("linked_trial_id", ""))
			if not trial_id.is_empty():
				var cleared := GameState.is_trial_cleared(trial_id)
				var e_pos := pos + Vector2(8.0, -7.0)
				if cleared:
					draw_circle(e_pos, 3.0, Color(1.0, 0.86, 0.28, alpha))
				else:
					draw_arc(e_pos, 3.0, 0.0, TAU, 10, Color(0.65, 0.72, 0.82, alpha * 0.8), 1.0)

			# Temporal Rift Outbreak Pulsing Cyan Icon (top-left offset on Mesozoic Basin routes)
			if not GameState.get_outbreak_for_zone(nid).is_empty():
				var o_pos := pos + Vector2(-9.0, -7.0)
				draw_arc(o_pos, 4.2 + sin(_t * 5.0) * 1.0, 0.0, TAU, 14, Color(0.20, 0.98, 1.0, 0.75 * pulse), 1.2)
				draw_colored_polygon(PackedVector2Array([
					o_pos + Vector2(0.0, -3.2), o_pos + Vector2(3.2, 0.0),
					o_pos + Vector2(0.0, 3.2), o_pos + Vector2(-3.2, 0.0),
				]), Color(0.32, 0.98, 1.0, alpha))

			# Legendary Fossil / Sanctuary Star Marker (bottom-right offset when unlocked & uncaptured)
			var leg_id := str(node.get("legendary_id", ""))
			if not leg_id.is_empty():
				var req_flag := str(node.get("legendary_required_flag", ""))
				var unlocked := req_flag.is_empty() or bool(GameState.get_flag(req_flag, false))
				var leg_st := GameState.get_legendary_state(leg_id)
				if unlocked and not GameState.is_legendary_captured(leg_id) and leg_st != "calmed":
					var l_pos := pos + Vector2(8.0, 7.0)
					draw_line(l_pos + Vector2(-3.0, 0.0), l_pos + Vector2(3.0, 0.0), Color(1.0, 0.72, 0.22, pulse), 1.2)
					draw_line(l_pos + Vector2(0.0, -3.0), l_pos + Vector2(0.0, 3.0), Color(0.22, 0.96, 1.0, pulse), 1.2)

			# Player Radar Beacon at current_zone_id
			if nid == cur_zone:
				var beacon_r := lerpf(7.0, 14.0, fmod(_t * 1.1, 1.0))
				var beacon_a := 1.0 - fmod(_t * 1.1, 1.0)
				draw_arc(pos, beacon_r, 0.0, TAU, 24, Color(0.24, 0.96, 1.0, beacon_a), 1.5)
				draw_circle(pos, 2.5, Color.WHITE)

			# Active Story Objective bouncing amber ! reticle
			if nid == obj_zone:
				var bob := sin(_t * 6.0) * 2.5
				var m_pos := pos + Vector2(0.0, -13.0 + bob)
				draw_colored_polygon(PackedVector2Array([
					m_pos + Vector2(0.0, -4.5), m_pos + Vector2(4.0, 0.0),
					m_pos + Vector2(0.0, 4.5), m_pos + Vector2(-4.0, 0.0),
				]), Color(1.0, 0.72, 0.18))
				draw_rect(Rect2(m_pos.x - 0.8, m_pos.y - 2.6, 1.6, 3.0), Color(0.06, 0.06, 0.08))
				draw_rect(Rect2(m_pos.x - 0.8, m_pos.y + 1.2, 1.6, 1.4), Color(0.06, 0.06, 0.08))

			# Crisp Selected Node Cursor Reticle
			if nid == sel_zone:
				var cr := 10.5 + sin(_t * 6.0) * 1.0
				draw_arc(pos, cr, 0.0, TAU, 24, Color(1.0, 0.92, 0.44, 0.96), 1.8)
