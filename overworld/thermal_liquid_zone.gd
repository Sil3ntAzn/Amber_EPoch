class_name ThermalLiquidZone
extends Area2D

## Drop-in Jurassic river ("water") or Triassic magma pool ("lava") traversal zone.
## Blocks OverworldPlayer via a synchronized shoreline StaticBody2D when is_skimming == false,
## offers a contextual "Deploy Thermal Skimmer?" prompt on interact when the gear is unlocked
## (Apex Trial 3), allows smooth gliding across the surface once active, automatically dismounts
## on exit back onto solid ground, and optionally rolls aquatic/magma wild encounters via GameState.

signal skimmer_prompt_opened(liquid_type: String)
signal skimmer_deployed(player: OverworldPlayer, liquid_type: String)
signal skim_encounter_rolled(encounter: Dictionary)

@export_group("Liquid Configuration")
@export_enum("water", "lava") var liquid_type: String = "water"
@export var zone_size: Vector2 = Vector2(96.0, 64.0)
@export var auto_deploy_on_interact: bool = false

@export_group("Skimming Wild Encounters")
@export var enable_skim_encounters: bool = true
@export var encounter_habitat_id: String = "" # Defaults to tidepool_coast (water) or basalt_caldera (lava)
@export var encounter_step_chance: float = 0.14
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true

@export_group("Visual Overrides")
@export var liquid_texture: Texture2D
@export var pixel_font: Font

var _area_col: CollisionShape2D = null
var _shore_blocker: _ShorelineBlockerBody = null
var _shore_col: CollisionShape2D = null
var _prompt_layer: CanvasLayer = null
var _active_player: OverworldPlayer = null
var _tracked_player: OverworldPlayer = null
var _anim_t: float = 0.0
var _step_dist_in_liquid: float = 0.0
var _last_skim_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	monitoring = true
	monitorable = true
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("thermal_liquid_zones"):
		add_to_group("thermal_liquid_zones")

	_ensure_structure()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)


func _exit_tree() -> void:
	_close_prompt(false)


func _ensure_structure() -> void:
	_area_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _area_col == null:
		_area_col = CollisionShape2D.new()
		_area_col.name = "CollisionShape2D"
		var a_shape := RectangleShape2D.new()
		a_shape.size = zone_size
		_area_col.shape = a_shape
		add_child(_area_col)
	elif _area_col.shape is RectangleShape2D:
		(_area_col.shape as RectangleShape2D).size = zone_size

	_shore_blocker = get_node_or_null("ShorelineBlocker") as _ShorelineBlockerBody
	if _shore_blocker == null:
		_shore_blocker = _ShorelineBlockerBody.new()
		_shore_blocker.name = "ShorelineBlocker"
		_shore_blocker.owner_zone = self
		add_child(_shore_blocker)
	_shore_col = _shore_blocker.get_node_or_null("ShoreCollision") as CollisionShape2D
	if _shore_col == null:
		_shore_col = CollisionShape2D.new()
		_shore_col.name = "ShoreCollision"
		var s_shape := RectangleShape2D.new()
		s_shape.size = zone_size
		_shore_col.shape = s_shape
		_shore_blocker.add_child(_shore_col)
	elif _shore_col.shape is RectangleShape2D:
		(_shore_col.shape as RectangleShape2D).size = zone_size


func is_shoreline_blocking() -> bool:
	return is_instance_valid(_shore_col) and not _shore_col.disabled


func set_shoreline_blocking(blocking: bool) -> void:
	if is_instance_valid(_shore_col):
		_shore_col.set_deferred("disabled", not blocking)
		_shore_col.disabled = not blocking


func get_effective_habitat_id() -> String:
	var clean := encounter_habitat_id.strip_edges().to_lower()
	if not clean.is_empty():
		return clean
	return "basalt_caldera" if liquid_type == "lava" else "tidepool_coast"


func get_field_gear_prompt_info() -> Dictionary:
	return {
		"gear_id": "thermal_skimmer",
		"action_label": "THERMAL SKIMMER",
		"unlocked": GameState.has_field_gear("thermal_skimmer"),
	}


func interact(player: OverworldPlayer = null) -> void:
	if is_instance_valid(_prompt_layer):
		return
	if is_instance_valid(player) and player.is_skimming:
		return

	var mount_can_cross: bool = liquid_type != "lava" and (MountSystem.can_cross_water() or (is_instance_valid(player) and bool(player.get_meta("can_cross_water", false))))
	if not GameState.has_field_gear("thermal_skimmer") and not mount_can_cross:
		BattleSFX.play_cue("cancel", self)
		var hint := (
			"Molten Triassic lava blocks the path. A Thermal Skimmer is required to glide across."
			if liquid_type == "lava"
			else "Deep Jurassic water blocks the path. A Thermal Skimmer is required to glide across."
		)
		_show_hint_banner(hint, Color(1.0, 0.50, 0.20))
		return

	_active_player = player
	if auto_deploy_on_interact:
		await confirm_deploy_skimmer(player)
		return

	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
	BattleSFX.play_cue("select", self)
	_open_deploy_prompt()
	skimmer_prompt_opened.emit(liquid_type)


func _open_deploy_prompt() -> void:
	_close_prompt(false)

	var layer := CanvasLayer.new()
	layer.name = "ThermalSkimmerPrompt"
	layer.layer = 86
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_prompt_layer = layer

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(root)

	var border_col := Color(1.0, 0.52, 0.18) if liquid_type == "lava" else Color(0.20, 0.92, 1.0)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 28.0
	panel.offset_right = -28.0
	panel.offset_top = -78.0
	panel.offset_bottom = -12.0
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.13, 0.97), border_col, 2, 8))
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = (
		"Superheated lava ripples ahead. Deploy Thermal Skimmer?"
		if liquid_type == "lava"
		else "Clear currents flow ahead. Deploy Thermal Skimmer?"
	)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(lbl, 8, Color(0.98, 0.96, 0.90))
	vbox.add_child(lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	var yes_btn := Button.new()
	yes_btn.text = "YES"
	_style_button(yes_btn, Color(0.24, 0.16, 0.10) if liquid_type == "lava" else Color(0.10, 0.24, 0.30), border_col)
	yes_btn.pressed.connect(func() -> void: confirm_deploy_skimmer(_active_player))
	row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "NO"
	_style_button(no_btn, Color(0.22, 0.12, 0.14), Color(0.78, 0.42, 0.44))
	no_btn.pressed.connect(cancel_prompt)
	row.add_child(no_btn)

	yes_btn.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_prompt_layer):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel_prompt()


func cancel_prompt() -> void:
	BattleSFX.play_cue("cancel", self)
	_close_prompt(true)


func confirm_deploy_skimmer(player: OverworldPlayer = null) -> void:
	var actor := player if is_instance_valid(player) else _active_player
	_close_prompt(false)
	if not is_instance_valid(actor):
		return

	set_shoreline_blocking(false)
	var step_dir := actor.facing_dir.normalized() if actor.facing_dir.length_squared() > 0.01 else global_position.direction_to(actor.global_position) * -1.0
	var raw_entry := actor.global_position + step_dir * 20.0
	# Clamp gently inside liquid zone bounds so the player lands squarely on the liquid surface
	var half := zone_size * 0.5 - Vector2(8.0, 8.0)
	var local_entry := to_local(raw_entry)
	local_entry.x = clampf(local_entry.x, -maxf(2.0, half.x), maxf(2.0, half.x))
	local_entry.y = clampf(local_entry.y, -maxf(2.0, half.y), maxf(2.0, half.y))
	var entry_world := to_global(local_entry)

	_tracked_player = actor
	_last_skim_pos = entry_world
	_step_dist_in_liquid = 0.0
	await actor.start_skimming(entry_world, liquid_type, self)
	skimmer_deployed.emit(actor, liquid_type)


func _close_prompt(unlock_player: bool) -> void:
	if is_instance_valid(_prompt_layer):
		_prompt_layer.queue_free()
	_prompt_layer = null
	if unlock_player and is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null


func _on_body_entered(body: Node) -> void:
	if body is OverworldPlayer:
		var pl := body as OverworldPlayer
		_tracked_player = pl
		_last_skim_pos = pl.global_position
		pl.register_liquid_zone_overlap(self, true)


func _on_body_exited(body: Node) -> void:
	if body is OverworldPlayer:
		var pl := body as OverworldPlayer
		pl.register_liquid_zone_overlap(self, false)
		if _tracked_player == pl:
			_tracked_player = null
		if not pl.is_skimming:
			set_shoreline_blocking(true)


func roll_skim_encounter(force: bool = false) -> Dictionary:
	if not enable_skim_encounters and not force:
		return {}
	if not force and randf() > encounter_step_chance:
		return {}
	var hab := get_effective_habitat_id()
	var encounter := GameState.roll_habitat_encounter(hab)
	skim_encounter_rolled.emit(encounter)
	return encounter


func _physics_process(delta: float) -> void:
	_anim_t += delta

	# Keep shoreline collision synchronized with player's live skimming state
	var pl_node: OverworldPlayer = _tracked_player
	if not is_instance_valid(pl_node) and is_inside_tree() and get_tree() != null:
		var found := get_tree().get_first_node_in_group("player")
		if found is OverworldPlayer:
			pl_node = found as OverworldPlayer

	if is_instance_valid(pl_node):
		set_shoreline_blocking(not pl_node.is_skimming)
		if pl_node.is_skimming and _tracked_player == pl_node and enable_skim_encounters and not pl_node.movement_locked:
			var moved := _last_skim_pos.distance_to(pl_node.global_position)
			_last_skim_pos = pl_node.global_position
			_step_dist_in_liquid += moved
			if _step_dist_in_liquid >= 28.0:
				_step_dist_in_liquid = 0.0
				var enc := roll_skim_encounter(false)
				if not enc.is_empty() and auto_launch_battle and not battle_scene_path.is_empty():
					var ctx: Dictionary = {
						"mode": "wild",
						"encounter": enc,
						"habitat_id": get_effective_habitat_id(),
						"weather": int(enc.get("weather", GameState.current_overworld_weather)),
					}
					GameState.launch_battle(ctx, pl_node, battle_scene_path)

	queue_redraw()


func _show_hint_banner(msg: String, border_col: Color) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 85
	get_parent().add_child(layer)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 28.0
	panel.offset_right = -28.0
	panel.offset_top = -54.0
	panel.offset_bottom = -14.0
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.13, 0.96), border_col, 2, 6))
	layer.add_child(panel)

	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(lbl, 8, Color(0.98, 0.94, 0.86))
	panel.add_child(lbl)

	var l_tw := layer.create_tween()
	l_tw.tween_interval(2.2)
	l_tw.tween_callback(layer.queue_free)
	HD2DDialogueBox.attach_dismiss_on_confirm(layer, l_tw)


func _draw() -> void:
	var rect := Rect2(-zone_size * 0.5, zone_size)
	if liquid_texture != null:
		draw_texture_rect(liquid_texture, rect, true)
		return

	if liquid_type == "lava":
		# Molten Triassic lava pool with glowing convection veins and cooled obsidian shoreline
		draw_rect(rect, Color(0.76, 0.22, 0.06, 0.96))
		draw_rect(rect.grow(-3.0), Color(0.96, 0.42, 0.10, 0.92))
		var rows := maxi(2, int(zone_size.y / 14.0))
		for r in range(rows):
			var y := rect.position.y + 8.0 + float(r) * 14.0
			var shift := sin(_anim_t * 2.4 + float(r) * 1.4) * 6.0
			draw_line(
				Vector2(rect.position.x + 8.0 + shift, y),
				Vector2(rect.end.x - 8.0 + shift * 0.6, y + 2.0),
				Color(1.0, 0.82, 0.26, 0.72),
				2.0
			)
		draw_rect(rect, Color(0.24, 0.14, 0.12), false, 2.5)
	else:
		# Bioluminescent Jurassic river with crisp pixel wave crests
		draw_rect(rect, Color(0.08, 0.34, 0.54, 0.95))
		draw_rect(rect.grow(-3.0), Color(0.12, 0.46, 0.70, 0.92))
		var rows := maxi(2, int(zone_size.y / 12.0))
		for r in range(rows):
			var y := rect.position.y + 7.0 + float(r) * 12.0
			var shift := sin(_anim_t * 3.0 + float(r) * 1.1) * 7.0
			draw_line(
				Vector2(rect.position.x + 8.0 + shift, y),
				Vector2(rect.position.x + zone_size.x * 0.45 + shift, y),
				Color(0.55, 0.94, 1.0, 0.62),
				1.5
			)
			draw_line(
				Vector2(rect.position.x + zone_size.x * 0.56 - shift * 0.5, y + 3.0),
				Vector2(rect.end.x - 8.0 - shift * 0.5, y + 3.0),
				Color(0.55, 0.94, 1.0, 0.50),
				1.5
			)
		draw_rect(rect, Color(0.62, 0.92, 0.98, 0.75), false, 2.0)


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	return sb


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 8)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border.darkened(0.25), 1, 4))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.16), border, 2, 4))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.18), border, 2, 4))
	btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))


class _ShorelineBlockerBody extends StaticBody2D:
	var owner_zone: ThermalLiquidZone = null

	func interact(player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_zone):
			owner_zone.interact(player)

	func get_field_gear_prompt_info() -> Dictionary:
		if is_instance_valid(owner_zone):
			return owner_zone.get_field_gear_prompt_info()
		return {}
