class_name EpochCitadelHub
extends BuildingInterior

## Gen 5 (Black 2 & White 2) Paleo-Tech Epoch Citadel Central Plaza.
## Features 4 any-order Epoch Council chamber portals (Kaelen, Lyra, Vance, Petra)
## with pulsing era conduit beacons that lock into solid gold once cleared,
## a central storm-glass elevator to ApexObservatory (unlocked at 4/4 cleared),
## and a run-commitment exit confirmation modal when leaving mid-gauntlet.

signal chamber_entered(councilor_id: String, scene_path: String)
signal chamber_reentry_blocked(councilor_id: String)
signal elevator_blocked(cleared_count: int, total_count: int)
signal elevator_ascended(target_scene: String)
signal leave_confirm_opened
signal citadel_abandoned

const CHAMBER_SPECS: Array[Dictionary] = [
	{
		"councilor_id": "kaelen",
		"label": "KAELEN",
		"era": "TRIASSIC",
		"pos": Vector2(-112.0, -56.0),
		"color": Color(1.0, 0.44, 0.16),
		"scene_path": "res://overworld/chambers/council_kaelen.tscn",
	},
	{
		"councilor_id": "lyra",
		"label": "LYRA",
		"era": "JURASSIC",
		"pos": Vector2(-112.0, 32.0),
		"color": Color(0.26, 0.92, 0.48),
		"scene_path": "res://overworld/chambers/council_lyra.tscn",
	},
	{
		"councilor_id": "vance",
		"label": "VANCE",
		"era": "CRETACEOUS",
		"pos": Vector2(112.0, -56.0),
		"color": Color(0.18, 0.90, 1.0),
		"scene_path": "res://overworld/chambers/council_vance.tscn",
	},
	{
		"councilor_id": "petra",
		"label": "PETRA",
		"era": "TECTONIC",
		"pos": Vector2(112.0, 32.0),
		"color": Color(0.96, 0.72, 0.24),
		"scene_path": "res://overworld/chambers/council_petra.tscn",
	},
]

@export_group("Epoch Citadel Routing")
@export_file("*.tscn") var observatory_scene_path: String = "res://overworld/apex_observatory.tscn"
@export var perform_scene_change: bool = true

var chamber_portals: Dictionary = {} # councilor_id -> _ChamberPortalNode
var central_elevator: _CitadelElevatorNode = null

var _hub_hud_layer: CanvasLayer = null
var _status_banner_panel: PanelContainer = null
var _status_label: Label = null
var _toast_label: Label = null
var _confirm_layer: CanvasLayer = null
var _confirm_yes_btn: Button = null
var _confirm_no_btn: Button = null
var _portal_busy: bool = false


func _ready() -> void:
	interior_preset = "custom"
	hd2d_room_kind_override = "epoch_citadel_hub"
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Vector2(368.0, 260.0)
	if accent_color.a <= 0.01:
		accent_color = Color(0.20, 0.92, 1.0)
	if secondary_accent.a <= 0.01:
		secondary_accent = Color(1.0, 0.78, 0.26)
	override_follower_policy = true
	allow_follower = true
	_title_text = "EPOCH CITADEL PLAZA"

	super._ready()
	if GameState != null:
		GameState.mark_zone_visited("epoch_citadel_hub", false, false)
		GameState.set_flag("map_discovered_epoch_citadel_hub", true, false)
	_build_citadel_hud()
	if not GameState.citadel_run_changed.is_connected(_on_citadel_run_changed):
		GameState.citadel_run_changed.connect(_on_citadel_run_changed)
	refresh_hub_state()


func _exit_tree() -> void:
	if GameState.citadel_run_changed.is_connected(_on_citadel_run_changed):
		GameState.citadel_run_changed.disconnect(_on_citadel_run_changed)


func _populate_preset_contents() -> void:
	if entities_layer.get_node_or_null("CitadelPlaza") != null:
		return
	var plaza := Node2D.new()
	plaza.name = "CitadelPlaza"
	plaza.y_sort_enabled = true
	plaza.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(plaza)

	# 1. Four Any-Order Chamber Portals around the central plaza
	chamber_portals.clear()
	for spec in CHAMBER_SPECS:
		var cid: String = str(spec["councilor_id"])
		var portal := _ChamberPortalNode.new()
		portal.name = "Portal_%s" % cid.capitalize()
		portal.councilor_id = cid
		portal.councilor_label = str(spec["label"])
		portal.era_label = str(spec["era"])
		portal.era_color = spec["color"] as Color
		portal.target_scene_path = str(spec["scene_path"])
		portal.position = spec["pos"] as Vector2
		portal.owner_hub = self
		plaza.add_child(portal)
		chamber_portals[cid] = portal

	# 2. Central Storm-Glass Elevator to Apex Observatory
	central_elevator = _CitadelElevatorNode.new()
	central_elevator.name = "CentralStormGlassElevator"
	central_elevator.position = Vector2(0.0, -24.0)
	central_elevator.owner_hub = self
	plaza.add_child(central_elevator)


func _build_citadel_hud() -> void:
	_hub_hud_layer = CanvasLayer.new()
	_hub_hud_layer.name = "CitadelHubHUD"
	_hub_hud_layer.layer = 62
	add_child(_hub_hud_layer)

	var top_right := MarginContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -210.0
	top_right.offset_right = -8.0
	top_right.offset_top = 8.0
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hub_hud_layer.add_child(top_right)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_theme_constant_override("separation", 3)
	top_right.add_child(vbox)

	_status_banner_panel = PanelContainer.new()
	_status_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_banner_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_status_banner_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 5.0, 10.0, 5.0)
	)
	vbox.add_child(_status_banner_panel)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_status_label, 8, Color(1.0, 0.90, 0.42))
	_status_banner_panel.add_child(_status_label)

	var toast_panel := PanelContainer.new()
	toast_panel.name = "CitadelToastPanel"
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	toast_panel.visible = false
	var t_sb := StyleBoxFlat.new()
	t_sb.bg_color = Color(0.06, 0.09, 0.16, 0.92)
	t_sb.border_color = Color("#C89848")
	t_sb.set_border_width_all(1)
	t_sb.content_margin_left = 8.0
	t_sb.content_margin_right = 8.0
	t_sb.content_margin_top = 3.0
	t_sb.content_margin_bottom = 3.0
	toast_panel.add_theme_stylebox_override("panel", t_sb)
	vbox.add_child(toast_panel)

	_toast_label = Label.new()
	_toast_label.visible = false
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_toast_label, 7, Color(0.55, 0.96, 1.0))
	_toast_label.visibility_changed.connect(func() -> void:
		if is_instance_valid(toast_panel):
			toast_panel.visible = _toast_label.visible
	)
	toast_panel.add_child(_toast_label)


func _on_citadel_run_changed(_active: bool, _cleared: Array[String]) -> void:
	refresh_hub_state()


func refresh_hub_state() -> void:
	var cleared_count: int = GameState.citadel_cleared_councilors.size()
	var total_count: int = GameState.CITADEL_COUNCILOR_IDS.size()
	var all_done: bool = GameState.all_councilors_cleared()

	for raw_id in chamber_portals.keys():
		var cid: String = str(raw_id)
		var portal: _ChamberPortalNode = chamber_portals[cid] as _ChamberPortalNode
		portal.set_cleared(GameState.is_councilor_cleared(cid))

	if is_instance_valid(central_elevator):
		central_elevator.set_unlocked(all_done, cleared_count, total_count)

	if is_instance_valid(_status_label):
		if all_done:
			_status_label.text = "EPOCH COUNCIL: %d / %d CLEARED — CENTRAL ELEVATOR ACTIVE!" % [cleared_count, total_count]
			_status_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.88))
		else:
			_status_label.text = "EPOCH COUNCIL: %d / %d CLEARED" % [cleared_count, total_count]
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))


func _show_toast(msg: String, col: Color = Color(0.55, 0.96, 1.0)) -> void:
	if not is_instance_valid(_toast_label):
		return
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", col)
	_toast_label.visible = true


func enter_chamber(councilor_id: String) -> bool:
	if _portal_busy or is_instance_valid(_confirm_layer):
		return false
	var key := councilor_id.strip_edges().to_lower()
	if not chamber_portals.has(key):
		return false

	if GameState.is_councilor_cleared(key):
		BattleSFX.play_cue("cancel", self)
		_show_toast("CHAMBER SEALED — %s ALREADY DEFEATED!" % key.to_upper(), Color(1.0, 0.82, 0.30))
		chamber_reentry_blocked.emit(key)
		return false

	_portal_busy = true
	GameState.start_citadel_run()
	if is_instance_valid(player):
		player.set_movement_locked(true)

	var portal: _ChamberPortalNode = chamber_portals[key] as _ChamberPortalNode
	BattleSFX.play_cue("door_slide", self)
	chamber_entered.emit(key, portal.target_scene_path)

	if perform_scene_change and not portal.target_scene_path.is_empty():
		await GameState.transition_to_scene(portal.target_scene_path, "", fade_duration)
	else:
		_portal_busy = false
		if is_instance_valid(player):
			player.set_movement_locked(false)
	return true


func enter_elevator() -> bool:
	if _portal_busy or is_instance_valid(_confirm_layer):
		return false

	var cleared_count: int = GameState.citadel_cleared_councilors.size()
	var total_count: int = GameState.CITADEL_COUNCILOR_IDS.size()
	if not GameState.all_councilors_cleared():
		BattleSFX.play_cue("cancel", self)
		_show_toast("ELEVATOR LOCKED — EPOCH COUNCIL: %d / %d CLEARED" % [cleared_count, total_count], Color(1.0, 0.46, 0.36))
		elevator_blocked.emit(cleared_count, total_count)
		return false

	_portal_busy = true
	if is_instance_valid(player):
		player.set_movement_locked(true)

	BattleSFX.play_cue("evolve", self)
	elevator_ascended.emit(observatory_scene_path)

	if perform_scene_change and not observatory_scene_path.is_empty():
		await GameState.transition_to_scene(observatory_scene_path, "", fade_duration)
	else:
		_portal_busy = false
		if is_instance_valid(player):
			player.set_movement_locked(false)
	return true


func is_leave_confirm_open() -> bool:
	return is_instance_valid(_confirm_layer)


func trigger_exit(triggering_player: Node2D = null, do_scene_change: bool = true) -> void:
	if _is_exiting or _portal_busy:
		return

	# Run Commitment Check: leaving mid-gauntlet requires explicit confirmation
	if GameState.citadel_run_active or not GameState.citadel_cleared_councilors.is_empty():
		_open_leave_confirmation(triggering_player, do_scene_change)
		return

	await super.trigger_exit(triggering_player, do_scene_change and perform_scene_change)


func _open_leave_confirmation(triggering_player: Node2D, do_scene_change: bool) -> void:
	if is_instance_valid(_confirm_layer):
		return
	var actor := triggering_player if is_instance_valid(triggering_player) else player
	if is_instance_valid(actor) and actor.has_method("set_movement_locked"):
		actor.call("set_movement_locked", true)

	_confirm_layer = CanvasLayer.new()
	_confirm_layer.name = "CitadelLeaveConfirm"
	_confirm_layer.layer = 88
	_confirm_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_confirm_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_confirm_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(288.0, 0.0)
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.09, 0.16, 0.98), Color(1.0, 0.56, 0.24), 2, 9))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	panel.add_child(vbox)

	var warn := Label.new()
	warn.text = "LEAVE THE CITADEL?\nCURRENT COUNCIL PROGRESS WILL RESET."
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(warn, 8, Color(1.0, 0.86, 0.36))
	vbox.add_child(warn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	_confirm_yes_btn = _make_btn("YES — LEAVE", Color(0.32, 0.12, 0.14), Color(1.0, 0.42, 0.36))
	_confirm_yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_yes_btn.pressed.connect(confirm_leave_citadel.bind(actor, do_scene_change))
	row.add_child(_confirm_yes_btn)

	_confirm_no_btn = _make_btn("NO — STAY", Color(0.10, 0.22, 0.30), Color(0.20, 0.94, 1.0))
	_confirm_no_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_no_btn.pressed.connect(cancel_leave_citadel.bind(actor))
	row.add_child(_confirm_no_btn)

	_confirm_no_btn.grab_focus()
	BattleSFX.play_cue("parry", self)
	leave_confirm_opened.emit()


func confirm_leave_citadel(actor: Node2D = null, do_scene_change: bool = true) -> void:
	if is_instance_valid(_confirm_layer):
		_confirm_layer.queue_free()
	_confirm_layer = null
	GameState.reset_citadel_run()
	citadel_abandoned.emit()
	await super.trigger_exit(actor, do_scene_change and perform_scene_change)


func cancel_leave_citadel(actor: Node2D = null) -> void:
	if is_instance_valid(_confirm_layer):
		_confirm_layer.queue_free()
	_confirm_layer = null
	BattleSFX.play_cue("cancel", self)
	var target_actor := actor if is_instance_valid(actor) else player
	if is_instance_valid(target_actor):
		# Nudge player slightly north of the exit pad so it does not re-trigger immediately
		target_actor.global_position += Vector2(0.0, -18.0)
		if target_actor.has_method("set_movement_locked"):
			target_actor.call("set_movement_locked", false)
	_exit_grace_timer = 0.40


func _make_style(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb


func _make_btn(text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 8)
	btn.add_theme_stylebox_override("normal", _make_style(bg, border.darkened(0.20), 1, 4))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border, 2, 4))
	btn.add_theme_stylebox_override("focus", _make_style(bg.lightened(0.18), Color(1.0, 0.88, 0.30), 2, 4))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	return btn


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


# ==============================================================================
# Procedural Chamber Portal & Central Storm-Glass Elevator Nodes
# ==============================================================================

class _ChamberPortalNode extends Area2D:
	var councilor_id: String = "kaelen"
	var councilor_label: String = "KAELEN"
	var era_label: String = "TRIASSIC"
	var era_color: Color = Color(1.0, 0.44, 0.16)
	var target_scene_path: String = ""
	var owner_hub: EpochCitadelHub = null

	var _cleared: bool = false
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		monitoring = true
		monitorable = true
		add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(36.0, 26.0)
		col.shape = shape
		add_child(col)
		body_entered.connect(_on_body_entered)

	func set_cleared(val: bool) -> void:
		_cleared = val
		queue_redraw()

	func is_cleared() -> bool:
		return _cleared

	func interact(_player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_hub):
			owner_hub.enter_chamber(councilor_id)

	func _on_body_entered(body: Node) -> void:
		if body is Node2D and body.is_in_group("player") and is_instance_valid(owner_hub):
			owner_hub.enter_chamber(councilor_id)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.62 + 0.38 * sin(_t * 4.2)
		var locked_gold := Color(1.0, 0.82, 0.24)
		var active_col := locked_gold if _cleared else era_color

		# Basalt-titanium portal threshold pad
		draw_rect(Rect2(-22.0, -16.0, 44.0, 32.0), Color(0.14, 0.17, 0.24))
		draw_rect(Rect2(-22.0, -16.0, 44.0, 32.0), active_col, false, 2.0)

		# Inner glowing conduit beacon (pulsing era color when open, solid gold seal when cleared)
		if _cleared:
			draw_rect(Rect2(-18.0, -12.0, 36.0, 24.0), Color(0.28, 0.22, 0.08, 0.92))
			draw_circle(Vector2.ZERO, 8.0, locked_gold)
			draw_circle(Vector2.ZERO, 4.0, Color(1.0, 0.96, 0.72))
		else:
			draw_rect(Rect2(-18.0, -12.0, 36.0, 24.0), Color(era_color.r, era_color.g, era_color.b, 0.22 * pulse))
			draw_arc(Vector2.ZERO, 9.5 + 1.5 * pulse, 0.0, TAU, 24, Color(era_color.r, era_color.g, era_color.b, 0.92 * pulse), 2.0)
			draw_circle(Vector2.ZERO, 4.5, Color(era_color.r, era_color.g, era_color.b, 0.85))

		var f := ThemeDB.fallback_font
		var caption := ("%s ★" % councilor_label) if _cleared else councilor_label
		draw_string(f, Vector2(-24.0, -20.0), caption, HORIZONTAL_ALIGNMENT_CENTER, 48, 7, active_col.lightened(0.20))
		var sub := "CLEARED" if _cleared else era_label
		draw_string(f, Vector2(-24.0, 24.0), sub, HORIZONTAL_ALIGNMENT_CENTER, 48, 6, Color(0.84, 0.90, 0.98))


class _CitadelElevatorNode extends Area2D:
	var owner_hub: EpochCitadelHub = null
	var _unlocked: bool = false
	var _cleared_count: int = 0
	var _total_count: int = 4
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		monitoring = true
		monitorable = true
		add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 24.0
		col.shape = shape
		add_child(col)
		body_entered.connect(_on_body_entered)

	func set_unlocked(unlocked: bool, cleared: int, total: int) -> void:
		_unlocked = unlocked
		_cleared_count = cleared
		_total_count = total
		queue_redraw()

	func is_unlocked() -> bool:
		return _unlocked

	func interact(_player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_hub):
			owner_hub.enter_elevator()

	func _on_body_entered(body: Node) -> void:
		if body is Node2D and body.is_in_group("player") and is_instance_valid(owner_hub):
			owner_hub.enter_elevator()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.60 + 0.40 * sin(_t * 5.0)
		var ring_col := Color(0.20, 0.94, 1.0) if _unlocked else Color(0.45, 0.50, 0.60)
		var amber_col := Color(1.0, 0.80, 0.24)

		# Octagonal storm-glass lift platform
		draw_circle(Vector2.ZERO, 26.0, Color(0.10, 0.14, 0.22))
		draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 32, ring_col, 2.5)
		draw_arc(Vector2.ZERO, 19.0, _t * 1.4, _t * 1.4 + TAU * 0.72, 24, amber_col if _unlocked else Color(0.32, 0.36, 0.44), 1.5)

		# Four radial councilor progress pips around the elevator rim
		for i in range(4):
			var ang := -PI * 0.75 + float(i) * (TAU * 0.25)
			var pip_pos := Vector2(cos(ang), sin(ang)) * 22.0
			var lit := i < _cleared_count
			draw_circle(pip_pos, 3.2, amber_col if lit else Color(0.20, 0.24, 0.32))

		if _unlocked:
			# Glowing vertical amber-cyan ascension lift beam
			draw_rect(Rect2(-14.0, -76.0, 28.0, 76.0), Color(0.20, 0.94, 1.0, 0.18 + 0.14 * pulse))
			draw_rect(Rect2(-7.0, -76.0, 14.0, 76.0), Color(1.0, 0.84, 0.32, 0.22 + 0.16 * pulse))
			draw_circle(Vector2.ZERO, 12.0, Color(0.26, 0.96, 1.0, 0.45 * pulse))

		var f := ThemeDB.fallback_font
		var txt := "APEX LIFT READY" if _unlocked else ("%d / %d CLEARED" % [_cleared_count, _total_count])
		draw_string(f, Vector2(-42.0, 38.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 84, 7, Color(0.45, 0.98, 1.0) if _unlocked else Color(0.84, 0.88, 0.94))
