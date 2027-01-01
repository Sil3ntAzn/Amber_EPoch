class_name HubInteriorBase
extends Node2D

## Reusable Gen 5 (Black 2 & White 2) Carved-Bronze & Dark-Basalt Hub Interior Base
## (res://scripts/world/interiors/HubInteriorBase.gd).
##
## Standards enforced on every derived interior:
##  - TEXTURE_FILTER_NEAREST across root, architectural canvas, entities, props, and UI.
##  - y_sort_enabled = true on YSortEntities (player, follower, NPCs, desks, props).
##  - Integer-snapped Marker2D (`entry_door`) & ZoneTransitionPortal (`ExitPortal`) declared in .tscn.
##  - Clean OverworldPlayer + OverworldFollowerDinosaur setup compatible with ZoneManager transitions.
##  - Carved aged-bronze 9-slice dialogue banner (ZERO StyleBoxFlat regressions).

signal interior_ready(interior_id: String)
signal dialogue_closed

const ExtendedRooms = preload("res://scripts/hd2d/hd2d_extended_rooms.gd")

@export var interior_id: String = "hub_interior"
@export var zone_id: String = "hub_interior"
@export var display_name: String = "HUB INTERIOR"
@export var habitat_subtitle: String = "KINDLE ISLES • INTERIOR"
@export var habitat_id: String = "triassic_basin"
@export var default_spawn_id: String = "entry_door"
@export var room_size: Vector2 = Vector2(368.0, 240.0)
@export var wall_thickness: float = 36.0
@export var allow_follower: bool = true
@export var void_color: Color = Color("#08080D")
@export var floor_primary: Color = Color("#2A262B")
@export var floor_secondary: Color = Color("#342E34")
@export var wall_color: Color = Color("#1E1B20")
@export var trim_bronze: Color = Color("#B8894A")
@export var accent_gold: Color = Color("#FFBE3B")

var player: OverworldPlayer = null
var follower: OverworldFollowerDinosaur = null
var active_camera: Camera2D = null
var ysort_entities: Node2D = null
var room_bounds: StaticBody2D = null
var pause_menu: OverworldPauseMenu = null
var pixel_font: Font = null
var title_font: Font = null

var _arch_canvas: _HubArchitectureCanvas = null
var hd2d_stage: HD2DInteriorStage = null
var _hub_npc_nodes: Array[Node] = []
var _hub_ambient_creatures: Array[Node] = []
var _anim_time: float = 0.0
var _active_modal: Node = null
var _dlg_layer: CanvasLayer = null
var _dlg_speaker_lbl: Label = null
var _dlg_body_lbl: Label = null
var _dlg_lines: PackedStringArray = PackedStringArray()
var _dlg_idx: int = 0
var _dlg_active: bool = false
var _dlg_typing: bool = false
var _dlg_vis_chars: float = 0.0
var _dlg_lockout: float = 0.0
var _dlg_on_done: Callable = Callable()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pixel_font = MesozoicUIStyle.get_pixel_font()
	title_font = MesozoicUIStyle.get_title_font()

	if not is_in_group("overworld_zones"):
		add_to_group("overworld_zones")
	if not is_in_group("building_interiors"):
		add_to_group("building_interiors")
	if GameState != null and GameState.is_riding_bicycle:
		GameState.set_riding_bicycle(false)

	_ensure_core_nodes()
	_snap_markers_and_portals()
	_build_perimeter_walls()
	_populate_interior()
	_setup_player_and_follower()
	_setup_clamped_camera()
	_setup_hd2d_hub_diorama()
	_mount_hub_zone_ribbon()
	_setup_dialogue_overlay()
	_mount_pause_menu()

	if WeatherManager != null:
		WeatherManager.on_interior_entered()
	if AudioManager != null and (ZoneManager == null or not ZoneManager.transition_owns_entry_hooks):
		AudioManager.enter_scene_audio(self, zone_id, "custom")

	if GameState != null:
		var clean_hid := zone_id.strip_edges().to_lower()
		if clean_hid.is_empty() or clean_hid == "hub_interior":
			clean_hid = interior_id.strip_edges().to_lower()
		if not clean_hid.is_empty() and clean_hid != "hub_interior":
			GameState.mark_zone_visited(clean_hid, false, false)
			GameState.set_flag("map_discovered_%s" % clean_hid, true, false)

	interior_ready.emit(interior_id)


func _mount_pause_menu() -> void:
	pause_menu = get_node_or_null("OverworldPauseMenu") as OverworldPauseMenu
	if pause_menu == null:
		pause_menu = OverworldPauseMenu.new()
		pause_menu.name = "OverworldPauseMenu"
		pause_menu.pixel_font = pixel_font
		add_child(pause_menu)


func is_blocking_pause_menu() -> bool:
	if _dlg_active or is_instance_valid(_active_modal):
		return true
	if is_instance_valid(player) and player.is_input_locked() and not player.is_sitting:
		return true
	return false


func _process(delta: float) -> void:
	_anim_time += delta
	if _dlg_active:
		if _dlg_lockout > 0.0:
			_dlg_lockout = maxf(0.0, _dlg_lockout - delta)
		if _dlg_typing and is_instance_valid(_dlg_body_lbl):
			var ff := TrainerSettings.get_dialogue_fast_forward_mult() if TrainerSettings != null else 1.0
			var cps := (TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0) * ff
			_dlg_vis_chars += cps * delta
			if int(_dlg_vis_chars) >= _dlg_body_lbl.text.length():
				_dlg_typing = false
				_dlg_body_lbl.visible_characters = -1
				_dlg_lockout = 0.12
			else:
				_dlg_body_lbl.visible_characters = int(_dlg_vis_chars)
	if is_instance_valid(_arch_canvas):
		_arch_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not _dlg_active:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var advance := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not advance and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and (k.keycode == KEY_E or k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER or k.keycode == KEY_Z):
			advance = true
	if not advance and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance = true
	if advance:
		get_viewport().set_input_as_handled()
		if _dlg_lockout > 0.0:
			return
		if _dlg_typing:
			_dlg_typing = false
			if is_instance_valid(_dlg_body_lbl):
				_dlg_body_lbl.visible_characters = -1
			_dlg_lockout = 0.12
			return
		_advance_dialogue()


func get_room_rect() -> Rect2:
	return Rect2((-room_size * 0.5).round(), room_size.round())


func _ensure_core_nodes() -> void:
	var void_bg := get_node_or_null("VoidBackdrop") as ColorRect
	if void_bg == null:
		void_bg = ColorRect.new()
		void_bg.name = "VoidBackdrop"
		add_child(void_bg)
	void_bg.color = void_color
	void_bg.z_index = -30
	void_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	void_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	void_bg.position = Vector2(-1024, -768)
	void_bg.size = Vector2(2048, 1536)

	_arch_canvas = get_node_or_null("ArchitectureCanvas") as _HubArchitectureCanvas
	if _arch_canvas == null:
		_arch_canvas = _HubArchitectureCanvas.new()
		_arch_canvas.name = "ArchitectureCanvas"
		add_child(_arch_canvas)
	_arch_canvas.owner_interior = self
	_arch_canvas.z_index = -10
	_arch_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	ysort_entities = get_node_or_null("YSortEntities") as Node2D
	if ysort_entities == null:
		ysort_entities = Node2D.new()
		ysort_entities.name = "YSortEntities"
		add_child(ysort_entities)
	ysort_entities.y_sort_enabled = true
	ysort_entities.z_index = 0
	ysort_entities.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	room_bounds = get_node_or_null("RoomBounds") as StaticBody2D
	if room_bounds == null:
		room_bounds = StaticBody2D.new()
		room_bounds.name = "RoomBounds"
		add_child(room_bounds)


func _snap_markers_and_portals() -> void:
	var sm := get_node_or_null("SpawnMarkers")
	if sm != null:
		for ch in sm.get_children():
			if ch is Marker2D:
				var m := ch as Marker2D
				m.position = m.position.round()
				if not m.is_in_group("spawn_points"):
					m.add_to_group("spawn_points")
	var warps := get_node_or_null("Warps")
	if warps != null:
		for ch in warps.get_children():
			if ch is Node2D:
				(ch as Node2D).position = (ch as Node2D).position.round()


func _build_perimeter_walls() -> void:
	for ch in room_bounds.get_children():
		ch.queue_free()
	var r := get_room_rect()
	var t := 16.0
	var exit_w := 44.0
	var half_exit := exit_w * 0.5
	# North wall
	add_solid_rect(room_bounds, Rect2(r.position.x - t, r.position.y - t, r.size.x + t * 2.0, wall_thickness + t))
	# West & East walls
	add_solid_rect(room_bounds, Rect2(r.position.x - t, r.position.y, t, r.size.y + t))
	add_solid_rect(room_bounds, Rect2(r.end.x, r.position.y, t, r.size.y + t))
	# South wall flanking the entrance mat
	var side_w := maxf(8.0, (r.size.x - exit_w) * 0.5)
	add_solid_rect(room_bounds, Rect2(r.position.x, r.end.y, side_w, t))
	add_solid_rect(room_bounds, Rect2(half_exit, r.end.y, side_w, t))
	add_solid_rect(room_bounds, Rect2(-half_exit - 4.0, r.end.y + 18.0, exit_w + 8.0, t))


func add_solid_rect(parent_body: StaticBody2D, bounds: Rect2) -> void:
	var col := CollisionShape2D.new()
	var shp := RectangleShape2D.new()
	shp.size = bounds.size.round()
	col.shape = shp
	col.position = (bounds.position + bounds.size * 0.5).round()
	parent_body.add_child(col)


## Override in subclasses to spawn NPCs, desks, alcoves, and colliders inside ysort_entities.
func _populate_interior() -> void:
	pass


## Override in subclasses to paint custom nearest-neighbor floor/wall architecture.
func _draw_room_architecture(canvas: CanvasItem, rect: Rect2, anim_time: float) -> void:
	canvas.draw_rect(rect, floor_primary, true)
	var wall_rect := Rect2(rect.position, Vector2(rect.size.x, wall_thickness))
	canvas.draw_rect(wall_rect, wall_color, true)
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y + wall_thickness - 3.0, rect.size.x, 3.0), trim_bronze, true)
	canvas.draw_rect(rect, trim_bronze, false, 2.0)
	# Subtle tiled floor checker
	var tile := 16.0
	var y := rect.position.y + wall_thickness
	var row := 0
	while y < rect.end.y:
		var x := rect.position.x
		var col_i := 0
		while x < rect.end.x:
			if (row + col_i) % 2 == 1:
				canvas.draw_rect(Rect2(x, y, minf(tile, rect.end.x - x), minf(tile, rect.end.y - y)), floor_secondary, true)
			x += tile
			col_i += 1
		y += tile
		row += 1
	# South exit welcome mat
	var mat_w := 44.0
	var mat_rect := Rect2(-mat_w * 0.5, rect.end.y - 12.0, mat_w, 12.0)
	canvas.draw_rect(mat_rect, Color("#7A2828"), true)
	canvas.draw_rect(mat_rect.grow(-2.0), Color("#B84638"), false, 1.0)
	var pulse := 0.55 + 0.35 * sin(anim_time * 3.8)
	canvas.draw_rect(Rect2(-8.0, rect.end.y - 5.0, 16.0, 2.0), Color(accent_gold.r, accent_gold.g, accent_gold.b, pulse), true)


func _setup_player_and_follower() -> void:
	player = ysort_entities.get_node_or_null("OverworldPlayer") as OverworldPlayer
	if player == null:
		player = OverworldPlayer.new()
		player.name = "OverworldPlayer"
		player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var p_col := CollisionShape2D.new()
		var p_shape := RectangleShape2D.new()
		p_shape.size = Vector2(12, 10)
		p_col.shape = p_shape
		player.add_child(p_col)
		var p_spr := BW2CharacterSprite.new()
		p_spr.name = "PlayerCharacterSprite"
		p_spr.target_height_px = 28.0
		p_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		player.add_child(p_spr)
		p_spr.set_character_role("player")
		ysort_entities.add_child(player)

	var spawn_marker := _resolve_entry_spawn_marker()
	var spawn_pos: Vector2 = spawn_marker.global_position.round() if spawn_marker != null else Vector2(0, int(round(room_size.y * 0.5 - 28.0)))
	player.global_position = spawn_pos
	player.set_facing_direction(Vector2.UP)
	player.set_input_locked(false)

	if allow_follower:
		follower = ysort_entities.get_node_or_null("OverworldFollowerDinosaur") as OverworldFollowerDinosaur
		if follower == null:
			follower = OverworldFollowerDinosaur.new()
			follower.name = "OverworldFollowerDinosaur"
			follower.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ysort_entities.add_child(follower)
		follower.player_path = follower.get_path_to(player)
		follower.sync_with_lead_party_member()
		follower.global_position = (spawn_pos + Vector2(0, 14)).round()
		if follower.has_method("reset_trail"):
			follower.call("reset_trail", spawn_pos)


func _resolve_entry_spawn_marker() -> Marker2D:
	var sm := get_node_or_null("SpawnMarkers")
	if sm != null:
		var wanted := default_spawn_id.strip_edges().to_lower()
		if GameState != null and not GameState.pending_warp_spawn_id.strip_edges().is_empty():
			wanted = GameState.pending_warp_spawn_id.strip_edges().to_lower()
		for ch in sm.get_children():
			if ch is Marker2D and ch.name.to_lower() == wanted:
				return ch as Marker2D
		for ch in sm.get_children():
			if ch is Marker2D and ch.name.to_lower() == "entry_door":
				return ch as Marker2D
		for ch in sm.get_children():
			if ch is Marker2D:
				return ch as Marker2D
	return null


func _setup_clamped_camera() -> void:
	if not is_instance_valid(player):
		return
	active_camera = player.get_node_or_null("InteriorCamera") as Camera2D
	if active_camera == null:
		active_camera = Camera2D.new()
		active_camera.name = "InteriorCamera"
		player.add_child(active_camera)
	active_camera.enabled = true
	active_camera.make_current()
	active_camera.position_smoothing_enabled = false
	var bounds := get_room_rect().grow(24.0)
	active_camera.limit_left = int(floor(bounds.position.x))
	active_camera.limit_top = int(floor(bounds.position.y))
	active_camera.limit_right = int(ceil(bounds.end.x))
	active_camera.limit_bottom = int(ceil(bounds.end.y))


func _setup_hd2d_hub_diorama() -> void:
	if not ExtendedRooms.is_extended_room(interior_id):
		return
	var void_bg := get_node_or_null("VoidBackdrop") as CanvasItem
	if is_instance_valid(void_bg):
		void_bg.visible = false
	if is_instance_valid(_arch_canvas):
		_arch_canvas.visible = false
	if is_instance_valid(ysort_entities):
		ysort_entities.modulate.a = 0.0
	if is_instance_valid(active_camera):
		active_camera.enabled = false
	hd2d_stage = HD2DInteriorStage.new()
	hd2d_stage.name = "HD2DInteriorStage_" + interior_id
	add_child(hd2d_stage)
	hd2d_stage.setup_room(interior_id, player, null, {
		"follower": follower,
		"assistants": _hub_npc_nodes,
		"ambient_creatures": _hub_ambient_creatures,
	})


func _mount_hub_zone_ribbon() -> void:
	if get_node_or_null("InteriorRibbonHUD") != null:
		return
	var hud := CanvasLayer.new()
	hud.name = "InteriorRibbonHUD"
	hud.layer = 36
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud.add_child(root)
	var ribbon := ZoneBannerRibbon.new()
	ribbon.name = "ZoneLocationRibbon"
	root.add_child(ribbon)
	ribbon.setup_banner(display_name, habitat_subtitle, ZoneBannerRibbon.DEFAULT_ACCENT, true, "")
	var hint_bar := ZoneBannerRibbon.create_control_hint_bar(
		"[WASD] Move  •  [E] Interact  •  [ESC] Menu",
		player,
		ZoneBannerRibbon.DEFAULT_ACCENT
	)
	root.add_child(hint_bar)


func _setup_dialogue_overlay() -> void:
	_dlg_layer = CanvasLayer.new()
	_dlg_layer.name = "HubDialogueLayer"
	_dlg_layer.layer = 75
	_dlg_layer.visible = false
	add_child(_dlg_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dlg_layer.add_child(root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -72.0
	margin.offset_left = 18.0
	margin.offset_right = -18.0
	margin.offset_bottom = -8.0
	margin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	margin.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)

	_dlg_speaker_lbl = Label.new()
	_dlg_speaker_lbl.add_theme_font_override("font", title_font)
	_dlg_speaker_lbl.add_theme_font_size_override("font_size", 6)
	_dlg_speaker_lbl.add_theme_color_override("font_color", Color("#FFBE3B"))
	vb.add_child(_dlg_speaker_lbl)

	_dlg_body_lbl = Label.new()
	_dlg_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_body_lbl.add_theme_font_override("font", pixel_font)
	_dlg_body_lbl.add_theme_font_size_override("font_size", 6)
	_dlg_body_lbl.add_theme_color_override("font_color", Color("#F5EED8"))
	vb.add_child(_dlg_body_lbl)


func _begin_hub_dialogue_line(txt: String) -> void:
	if not is_instance_valid(_dlg_body_lbl):
		return
	_dlg_body_lbl.text = txt
	var instant := TrainerSettings != null and TrainerSettings.is_instant_text_active()
	var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
	if instant or cps <= 0.0 or cps >= 500.0 or txt.is_empty():
		_dlg_typing = false
		_dlg_body_lbl.visible_characters = -1
		_dlg_lockout = 0.12
	else:
		_dlg_typing = true
		_dlg_vis_chars = 0.0
		_dlg_body_lbl.visible_characters = 0
		_dlg_lockout = 0.14


func show_dialogue(speaker: String, lines: PackedStringArray, on_done: Callable = Callable()) -> void:
	if lines.is_empty():
		if on_done.is_valid():
			on_done.call()
		return
	_dlg_lines = lines
	_dlg_idx = 0
	_dlg_on_done = on_done
	_dlg_active = true
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
	if is_instance_valid(_dlg_speaker_lbl):
		_dlg_speaker_lbl.text = speaker.to_upper()
	if is_instance_valid(_dlg_layer):
		_dlg_layer.visible = true
		if MesozoicUIStyle != null:
			MesozoicUIStyle.register_active_dialogue(_dlg_layer)
	_begin_hub_dialogue_line(_dlg_lines[0])
	if is_instance_valid(player):
		player.set_input_locked(true)


func _advance_dialogue() -> void:
	_dlg_idx += 1
	if _dlg_idx < _dlg_lines.size():
		_begin_hub_dialogue_line(_dlg_lines[_dlg_idx])
		return
	close_dialogue()


func close_dialogue() -> void:
	var cb := _dlg_on_done
	_dlg_on_done = Callable()
	_dlg_active = false
	_dlg_typing = false
	if is_instance_valid(_dlg_layer):
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(_dlg_layer)
		_dlg_layer.visible = false
	if is_instance_valid(player) and not is_instance_valid(_active_modal):
		player.set_input_locked(false)
	dialogue_closed.emit()
	if cb.is_valid():
		cb.call()


func open_modal(modal: Node) -> void:
	close_active_modal()
	if modal == null:
		return
	_active_modal = modal
	add_child(modal)
	if is_instance_valid(player):
		player.set_input_locked(true)
	if modal.has_signal("closed"):
		modal.connect("closed", _on_modal_closed, CONNECT_ONE_SHOT)
	modal.tree_exited.connect(_on_modal_closed, CONNECT_ONE_SHOT)


func close_active_modal() -> void:
	if is_instance_valid(_active_modal):
		_active_modal.queue_free()
	_active_modal = null
	if is_instance_valid(player) and not _dlg_active:
		player.set_input_locked(false)


func _on_modal_closed() -> void:
	_active_modal = null
	if is_instance_valid(player) and not _dlg_active:
		player.set_input_locked(false)


func add_hub_npc(
	node_name: String,
	pos: Vector2,
	role: String,
	facing: Vector2,
	plaque_label: String,
	on_interact: Callable
) -> StaticBody2D:
	var npc := _HubNPCInteractable.new()
	npc.name = node_name
	npc.position = pos.round()
	npc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	npc.on_interact_cb = on_interact
	npc.plaque_label = plaque_label
	npc.pixel_font = pixel_font

	var col := CollisionShape2D.new()
	var shp := RectangleShape2D.new()
	shp.size = Vector2(16, 14)
	col.shape = shp
	npc.add_child(col)

	var spr := BW2CharacterSprite.new()
	spr.name = "CharacterSprite"
	spr.target_height_px = 28.0
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	npc.add_child(spr)
	spr.set_character_role(role, preload("res://scripts/expedition/cast.gd").identity(npc, scene_file_path))
	spr.set_facing_dir(facing)
	npc.sprite_ref = spr
	npc.set_meta("character_role", role)
	npc.set_meta("base_facing", facing)
	# Counter/desk NPCs standing behind northern service counters stand slightly elevated so they read chest-up!
	if pos.y <= -40.0:
		npc.set_meta("hd2d_y_offset", 0.32)
	_hub_npc_nodes.append(npc)

	ysort_entities.add_child(npc)
	return npc


func add_hub_prop(
	node_name: String,
	pos: Vector2,
	collider_sz: Vector2,
	prop_kind: String,
	label_text: String,
	on_interact: Callable = Callable()
) -> StaticBody2D:
	var prop := _HubPropInteractable.new()
	prop.name = node_name
	prop.position = pos.round()
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	prop.prop_kind = prop_kind
	prop.label_text = label_text
	prop.box_size = collider_sz.round()
	prop.pixel_font = pixel_font
	prop.on_interact_cb = on_interact

	var col := CollisionShape2D.new()
	var shp := RectangleShape2D.new()
	shp.size = collider_sz.round()
	col.shape = shp
	prop.add_child(col)

	ysort_entities.add_child(prop)
	return prop


class _HubArchitectureCanvas extends Node2D:
	var owner_interior: HubInteriorBase = null

	func _draw() -> void:
		if owner_interior != null:
			owner_interior._draw_room_architecture(self, owner_interior.get_room_rect(), owner_interior._anim_time)


class _HubNPCInteractable extends StaticBody2D:
	var on_interact_cb: Callable = Callable()
	var plaque_label: String = ""
	var pixel_font: Font = null
	var sprite_ref: BW2CharacterSprite = null
	var enable_stroll: bool = false
	var stroll_axis: Vector2 = Vector2.DOWN
	var stroll_dist_px: float = 16.0
	var is_walking: bool = false
	var current_facing: Vector2 = Vector2.DOWN
	var _home_pos: Vector2 = Vector2.ZERO
	var _dir_sign: float = 1.0
	var _timer: float = 1.6
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		_home_pos = position
		var bf: Variant = get_meta("base_facing", Vector2.DOWN)
		current_facing = (bf as Vector2) if (bf is Vector2) else Vector2.DOWN
		_rng.seed = absi((name + plaque_label + str(int(position.x))).hash()) + 5113
		_timer = _rng.randf_range(1.2, 2.8)
		queue_redraw()

	func _process(delta: float) -> void:
		if not enable_stroll:
			is_walking = false
			return
		if (GameState != null and GameState.is_pause_menu_open) or (MesozoicUIStyle != null and MesozoicUIStyle.is_any_dialogue_open()):
			is_walking = false
			if is_instance_valid(sprite_ref):
				sprite_ref.update_locomotion(current_facing, false, false, delta)
			return
		var pl: OverworldPlayer = null
		if is_inside_tree() and get_tree() != null:
			var rp := get_tree().get_first_node_in_group("player")
			if rp is OverworldPlayer:
				pl = rp as OverworldPlayer
		if is_instance_valid(pl) and global_position.distance_to(pl.global_position) <= 34.0:
			is_walking = false
			var dp := pl.global_position - global_position
			if dp.length_squared() > 1.0:
				current_facing = Vector2.RIGHT if absf(dp.x) >= absf(dp.y) and dp.x >= 0.0 else (Vector2.LEFT if absf(dp.x) >= absf(dp.y) else (Vector2.DOWN if dp.y >= 0.0 else Vector2.UP))
				if is_instance_valid(sprite_ref):
					sprite_ref.update_locomotion(current_facing, false, false, delta)
			return
		if _timer > 0.0:
			_timer -= delta
			is_walking = false
			if is_instance_valid(sprite_ref):
				sprite_ref.update_locomotion(current_facing, false, false, delta)
			return
		var target := _home_pos + stroll_axis * (_dir_sign * stroll_dist_px)
		var diff := target - position
		var dist := diff.length()
		if dist <= 2.0:
			position = target
			_dir_sign = -_dir_sign
			is_walking = false
			var bf: Variant = get_meta("base_facing", Vector2.DOWN)
			current_facing = (bf as Vector2) if (bf is Vector2) else Vector2.DOWN
			_timer = _rng.randf_range(2.0, 4.0)
			if is_instance_valid(sprite_ref):
				sprite_ref.update_locomotion(current_facing, false, false, delta)
			return
		var sd := diff / maxf(0.001, dist)
		var next_p := position + sd * minf(dist, 20.0 * delta)
		var par := get_parent()
		var next_global: Vector2 = (par as Node2D).to_global(next_p) if par is Node2D else next_p
		if is_instance_valid(pl) and next_global.distance_to(pl.global_position) < 28.0:
			is_walking = false
			if is_instance_valid(sprite_ref):
				sprite_ref.update_locomotion(current_facing, false, false, delta)
			return
		position = next_p
		is_walking = true
		current_facing = Vector2.RIGHT if absf(sd.x) >= absf(sd.y) and sd.x >= 0.0 else (Vector2.LEFT if absf(sd.x) >= absf(sd.y) else (Vector2.DOWN if sd.y >= 0.0 else Vector2.UP))
		if is_instance_valid(sprite_ref):
			sprite_ref.update_locomotion(current_facing, true, false, delta)

	func interact(actor: OverworldPlayer = null) -> void:
		is_walking = false
		if is_instance_valid(actor) and is_instance_valid(sprite_ref):
			var d := (actor.global_position - global_position)
			if absf(d.x) > absf(d.y):
				current_facing = Vector2.RIGHT if d.x >= 0.0 else Vector2.LEFT
			else:
				current_facing = Vector2.DOWN if d.y >= 0.0 else Vector2.UP
			sprite_ref.update_locomotion(current_facing, false, false, 0.0)
		if on_interact_cb.is_valid():
			on_interact_cb.call(actor)

	func _draw() -> void:
		# Subtle elliptical pixel shadow
		draw_rect(Rect2(-6, 4, 12, 4), Color(0, 0, 0, 0.36), true)
		if not plaque_label.is_empty() and pixel_font != null:
			var sz := pixel_font.get_string_size(plaque_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
			var bw := ceilf(sz.x) + 8.0
			var bx := -bw * 0.5
			var by := -34.0
			draw_rect(Rect2(bx, by, bw, 10.0), Color(0.08, 0.07, 0.09, 0.88), true)
			draw_rect(Rect2(bx, by, bw, 10.0), Color("#B8894A"), false, 1.0)
			draw_string(pixel_font, Vector2(bx + 4.0, by + 7.5), plaque_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color("#FFE28A"))


class _HubPropInteractable extends StaticBody2D:
	var prop_kind: String = "desk"
	var label_text: String = ""
	var box_size: Vector2 = Vector2(48, 18)
	var pixel_font: Font = null
	var on_interact_cb: Callable = Callable()
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if on_interact_cb.is_valid() and not is_in_group("interactables"):
			add_to_group("interactables")
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if prop_kind in ["amber_basin", "brazier", "pc_terminal", "grand_pedestal", "plaque_lit"]:
			queue_redraw()

	func interact(actor: OverworldPlayer = null) -> void:
		if on_interact_cb.is_valid():
			on_interact_cb.call(actor)

	func _draw() -> void:
		var hw := box_size.x * 0.5
		var hh := box_size.y * 0.5
		match prop_kind:
			"desk", "desk_tower", "desk_tournament", "desk_dojo":
				var top_col := Color("#46382C")
				var trim_col := Color("#C49450")
				if prop_kind == "desk_tower":
					trim_col = Color("#FFBE3B")
				elif prop_kind == "desk_tournament":
					trim_col = Color("#E63946")
				elif prop_kind == "desk_dojo":
					trim_col = Color("#48CAE4")
				draw_rect(Rect2(-hw, -hh - 6, box_size.x, box_size.y + 6), Color("#201815"), true)
				draw_rect(Rect2(-hw + 1, -hh - 5, box_size.x - 2, 10), top_col, true)
				draw_rect(Rect2(-hw + 2, -hh + 5, box_size.x - 4, box_size.y - 6), Color("#302621"), true)
				draw_rect(Rect2(-hw, -hh - 6, box_size.x, box_size.y + 6), trim_col, false, 1.0)
				draw_rect(Rect2(-hw + 4, -hh + 7, box_size.x - 8, 2), trim_col, true)
			"amber_basin":
				var pulse := 0.72 + 0.28 * sin(_t * 4.5)
				draw_rect(Rect2(-16, -12, 32, 24), Color("#2A221E"), true)
				draw_rect(Rect2(-16, -12, 32, 24), Color("#B8894A"), false, 2.0)
				draw_rect(Rect2(-12, -8, 24, 16), Color(1.0, 0.74, 0.22, pulse), true)
				draw_rect(Rect2(-8, -5, 16, 10), Color(1.0, 0.94, 0.68, pulse), true)
				var rip := int(floor(_t * 4.0)) % 3
				draw_rect(Rect2(-4 - rip * 2, -2 - rip, 8 + rip * 4, 4 + rip * 2), Color("#FFFDF0"), false, 1.0)
			"pc_terminal":
				var blink := 0.65 + 0.35 * sin(_t * 5.0)
				draw_rect(Rect2(-12, -18, 24, 28), Color("#1E242E"), true)
				draw_rect(Rect2(-12, -18, 24, 28), Color("#987846"), false, 1.0)
				draw_rect(Rect2(-9, -15, 18, 12), Color(0.16, 0.78, 0.92, blink), true)
				draw_rect(Rect2(-7, -13, 14, 3), Color("#E6FFF9"), true)
				draw_rect(Rect2(-8, 1, 16, 6), Color("#2D3542"), true)
			"brazier":
				var fl := int(floor(_t * 7.0)) % 2
				draw_rect(Rect2(-8, -6, 16, 14), Color("#3A2B1D"), true)
				draw_rect(Rect2(-8, -6, 16, 14), Color("#C49450"), false, 1.0)
				draw_rect(Rect2(-5, -13 - fl, 10, 9 + fl), Color("#E85D1A"), true)
				draw_rect(Rect2(-3, -15 + fl, 6, 8), Color("#FFBE3B"), true)
				draw_rect(Rect2(-1, -12, 2, 4), Color("#FFFCE0"), true)
			"anvil":
				draw_rect(Rect2(-14, -8, 28, 16), Color("#1B1924"), true)
				draw_rect(Rect2(-14, -8, 28, 16), Color("#987846"), false, 1.0)
				draw_rect(Rect2(-10, -5, 20, 6), Color("#4A4E69"), true)
				draw_rect(Rect2(-6, -3, 12, 2), Color("#FFBE3B"), true)
			"apricorn_bench":
				draw_rect(Rect2(-hw, -hh, box_size.x, box_size.y), Color("#4E3524"), true)
				draw_rect(Rect2(-hw, -hh, box_size.x, box_size.y), Color("#B8894A"), false, 1.0)
				# Colorful Apricorn clusters on workbench
				var cols: Array[Color] = [Color("#E63946"), Color("#3A86FF"), Color("#FFBE3B"), Color("#2EC4B6"), Color("#FF8FA3"), Color("#9D4EDD")]
				for i in range(cols.size()):
					var ax := -hw + 6.0 + float(i) * 8.0
					if ax + 4.0 < hw:
						draw_rect(Rect2(ax, -3.0, 5.0, 5.0), cols[i], true)
			"plaque_lit", "plaque_locked":
				var lit := prop_kind == "plaque_lit"
				draw_rect(Rect2(-12, -16, 24, 20), Color("#261D18") if lit else Color("#19181D"), true)
				draw_rect(Rect2(-12, -16, 24, 20), Color("#FFBE3B") if lit else Color("#524B4A"), false, 1.0)
				var gem_col := Color("#FFD166") if lit else Color("#3A3844")
				draw_rect(Rect2(-5, -11, 10, 10), gem_col, true)
				if lit:
					var g := 0.75 + 0.25 * sin(_t * 4.0)
					draw_rect(Rect2(-3, -9, 6, 6), Color(1.0, 0.96, 0.78, g), true)
			"grand_pedestal":
				var pulse := 0.75 + 0.25 * sin(_t * 5.0)
				draw_rect(Rect2(-20, -14, 40, 28), Color("#2B262C"), true)
				draw_rect(Rect2(-20, -14, 40, 28), Color("#D8A648"), false, 2.0)
				draw_rect(Rect2(-14, -9, 28, 18), Color("#46382B"), true)
				draw_rect(Rect2(-8, -22, 16, 16), Color(1.0, 0.62, 0.16, pulse), true)
				draw_rect(Rect2(-5, -26, 10, 14), Color(1.0, 0.90, 0.42, pulse), true)
				draw_rect(Rect2(-2, -20, 4, 8), Color("#FFFDF0"), true)
			_:
				draw_rect(Rect2(-hw, -hh, box_size.x, box_size.y), Color("#362C24"), true)
				draw_rect(Rect2(-hw, -hh, box_size.x, box_size.y), Color("#B8894A"), false, 1.0)

		if not label_text.is_empty() and pixel_font != null:
			var sz := pixel_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
			var bw := ceilf(sz.x) + 8.0
			var bx := -bw * 0.5
			var by := -hh - 17.0
			draw_rect(Rect2(bx, by, bw, 10.0), Color(0.08, 0.07, 0.09, 0.88), true)
			draw_rect(Rect2(bx, by, bw, 10.0), Color("#B8894A"), false, 1.0)
			draw_string(pixel_font, Vector2(bx + 4.0, by + 7.5), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color("#FFE28A"))
