class_name HiddenGrottoInterior
extends BuildingInterior

## Standardized reusable Gen 5 Paleo-Tech Hidden Grotto ("Amber Hollows") sanctuary interior.
## One scene/script powers every Hidden Grotto in the world by reading GameState.active_grotto_id,
## guaranteeing a rare Hidden Ability creature on first discovery, applying Era ambient lighting
## (Triassic Ember / Jurassic Canopy / Cretaceous Storm), framing the clearing with basalt cliffs,
## glowing amber veins, cyan bioluminescent moss, and a central conduit-lit pedestal.

signal grotto_loaded(grotto_id: String, state: Dictionary)

const ERA_THEMES: Dictionary = {
	"Triassic": {
		"void_color": Color(0.05, 0.03, 0.03, 1.0),
		"accent": Color(1.0, 0.56, 0.18),
		"secondary": Color(0.20, 0.92, 0.96),
		"floor_base": Color(0.14, 0.11, 0.11),
		"floor_alt": Color(0.18, 0.13, 0.12),
		"wall_base": Color(0.20, 0.15, 0.15),
		"beam_color": Color(1.0, 0.72, 0.30, 0.18),
		"moss_color": Color(0.18, 0.86, 0.82),
		"mote_color": Color(1.0, 0.76, 0.30, 0.72),
	},
	"Jurassic": {
		"void_color": Color(0.02, 0.05, 0.04, 1.0),
		"accent": Color(0.32, 0.94, 0.50),
		"secondary": Color(0.98, 0.78, 0.24),
		"floor_base": Color(0.09, 0.17, 0.12),
		"floor_alt": Color(0.12, 0.21, 0.15),
		"wall_base": Color(0.12, 0.20, 0.16),
		"beam_color": Color(0.64, 1.0, 0.52, 0.16),
		"moss_color": Color(0.22, 0.94, 0.84),
		"mote_color": Color(0.54, 0.98, 0.62, 0.72),
	},
	"Cretaceous": {
		"void_color": Color(0.03, 0.04, 0.08, 1.0),
		"accent": Color(0.22, 0.90, 1.0),
		"secondary": Color(0.96, 0.66, 0.24),
		"floor_base": Color(0.10, 0.13, 0.20),
		"floor_alt": Color(0.13, 0.17, 0.25),
		"wall_base": Color(0.15, 0.19, 0.28),
		"beam_color": Color(0.34, 0.88, 1.0, 0.17),
		"moss_color": Color(0.26, 0.96, 0.98),
		"mote_color": Color(0.42, 0.92, 1.0, 0.74),
	},
}

const Hollow = preload("res://scripts/hd2d/hollow_landscape.gd")

@export_group("Grotto Configuration")
@export var fallback_grotto_id: String = "grotto_triassic_ridge"
@export var center_pedestal_offset: Vector2 = Vector2(0.0, -18.0)
@export var auto_launch_grotto_battle: bool = true

@export_group("Optional Pixel Art Overrides")
@export var sanctuary_floor_texture: Texture2D
@export var pedestal_texture: Texture2D

var resolved_grotto_id: String = ""
var resolved_era: String = "Triassic"
var current_grotto_state: Dictionary = {}
var center_marker: Marker2D = null
var spawn_node: GrottoSpawnNode = null

var _sanctuary_visual: _GrottoSanctuaryVisual = null
var _ambient_particles: CPUParticles2D = null
var _hud_layer: CanvasLayer = null
var _header_lbl: Label = null
var _ambient_note_lbl: Label = null
var _theme: Dictionary = ERA_THEMES["Triassic"]


func _ready() -> void:
	resolved_grotto_id = GameState.active_grotto_id.strip_edges().to_lower()
	if resolved_grotto_id.is_empty():
		resolved_grotto_id = fallback_grotto_id.strip_edges().to_lower()
	if resolved_grotto_id.is_empty():
		resolved_grotto_id = "grotto_triassic_ridge"
	GameState.active_grotto_id = resolved_grotto_id

	# Guarantee a Rare Creature on first-ever discovery of this Hollow
	current_grotto_state = GameState.ensure_grotto_initialized(resolved_grotto_id, false)

	var table := GameState.get_grotto_table(resolved_grotto_id)
	resolved_era = str(table.get("era", "Triassic"))
	_theme = ERA_THEMES.get(resolved_era, ERA_THEMES["Triassic"]) as Dictionary

	interior_preset = "custom"
	hd2d_room_kind_override = "hidden_grotto"
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Hollow.SIZE
	center_pedestal_offset = Hollow.plan(resolved_grotto_id).nest
	void_color = _theme["void_color"] as Color
	accent_color = _theme["accent"] as Color
	secondary_accent = _theme["secondary"] as Color
	override_follower_policy = true
	allow_follower = true
	_title_text = str(table.get("display_name", "AMBER HOLLOW")).to_upper()
	if sanctuary_floor_texture != null:
		room_floor_texture = sanctuary_floor_texture

	super._ready()
	if is_instance_valid(_sanctuary_visual):
		_sanctuary_visual.visible = false
	if is_instance_valid(_ambient_particles):
		_ambient_particles.visible = false

	# Override floor/wall palette with era-specific sanctuary colors
	_floor_base = _theme["floor_base"] as Color
	_floor_alt = _theme["floor_alt"] as Color
	_wall_base = _theme["wall_base"] as Color
	_title_text = str(table.get("display_name", "AMBER HOLLOW")).to_upper()

	if not GameState.grotto_cleared.is_connected(_on_grotto_cleared):
		GameState.grotto_cleared.connect(_on_grotto_cleared)

	_build_sanctuary_hud(table)
	_refresh_ambient_note()
	grotto_loaded.emit(resolved_grotto_id, current_grotto_state.duplicate(true))


func _get_extra_diorama_refs() -> Dictionary:
	return {
		"grotto_id": resolved_grotto_id,
		"era": resolved_era,
		"grotto_state": current_grotto_state,
		"spawn_node": spawn_node,
	}


func _exit_tree() -> void:
	if GameState.grotto_cleared.is_connected(_on_grotto_cleared):
		GameState.grotto_cleared.disconnect(_on_grotto_cleared)


func _populate_preset_contents() -> void:
	if entities_layer.get_node_or_null("GrottoSanctuaryRoot") != null:
		return

	Hollow.add_banks(_boundary_walls, resolved_grotto_id)
	# 1. Atmospheric sanctuary visual layer (basalt cliffs, amber veins, bioluminescent moss, light shaft)
	_sanctuary_visual = _GrottoSanctuaryVisual.new()
	_sanctuary_visual.name = "SanctuaryVisual"
	_sanctuary_visual.owner_grotto = self
	_sanctuary_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sanctuary_visual.z_index = -2
	add_child(_sanctuary_visual)

	var root := Node2D.new()
	root.name = "GrottoSanctuaryRoot"
	root.y_sort_enabled = true
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(root)

	# 2. Central Marker2D Pedestal
	center_marker = Marker2D.new()
	center_marker.name = "CenterPedestalMarker"
	center_marker.position = center_pedestal_offset
	root.add_child(center_marker)

	# 3. Drifting ambient sanctuary motes
	_ambient_particles = CPUParticles2D.new()
	_ambient_particles.name = "SanctuaryMotes"
	_ambient_particles.position = center_pedestal_offset + Vector2(0.0, 12.0)
	_ambient_particles.z_index = 4
	_ambient_particles.amount = 18
	_ambient_particles.lifetime = 2.4
	_ambient_particles.preprocess = 0.8
	_ambient_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ambient_particles.emission_rect_extents = Vector2(88.0, 56.0)
	_ambient_particles.direction = Vector2(0.15, -1.0)
	_ambient_particles.spread = 35.0
	_ambient_particles.gravity = Vector2(0.0, -4.0)
	_ambient_particles.initial_velocity_min = 6.0
	_ambient_particles.initial_velocity_max = 16.0
	_ambient_particles.scale_amount_min = 1.2
	_ambient_particles.scale_amount_max = 2.4
	_ambient_particles.color = _theme["mote_color"] as Color
	add_child(_ambient_particles)

	# 4. Spawn matching GrottoSpawnNode if clearing is occupied
	var status := str(current_grotto_state.get("status", "empty"))
	if status != "empty":
		spawn_node = GrottoSpawnNode.new()
		spawn_node.name = "GrottoSpawnNode"
		spawn_node.position = center_pedestal_offset
		spawn_node.auto_launch_battle = auto_launch_grotto_battle
		spawn_node.pixel_font = pixel_font
		spawn_node.configure_from_state(resolved_grotto_id, current_grotto_state)
		root.add_child(spawn_node)


func _on_grotto_cleared(cleared_id: String) -> void:
	if cleared_id == resolved_grotto_id:
		current_grotto_state = GameState.get_grotto_state(resolved_grotto_id)
		_refresh_ambient_note()


func _build_sanctuary_hud(table: Dictionary) -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "GrottoHUD"
	_hud_layer.layer = 32
	add_child(_hud_layer)

	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_bar.offset_left = -134.0
	top_bar.offset_right = -8.0
	top_bar.offset_top = 8.0
	top_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 4.0, 10.0, 4.0))
	_hud_layer.add_child(top_bar)

	_header_lbl = Label.new()
	_header_lbl.text = "%s   ·   EXIT  ↓" % resolved_era.to_upper()
	_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if pixel_font != null:
		_header_lbl.add_theme_font_override("font", pixel_font)
	_header_lbl.add_theme_font_size_override("font_size", 6)
	_header_lbl.add_theme_color_override("font_color", Color("#FFE082"))
	top_bar.add_child(_header_lbl)

	var note_center := CenterContainer.new()
	note_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	note_center.offset_left = 12.0
	note_center.offset_right = -12.0
	note_center.offset_top = -40.0
	note_center.offset_bottom = -22.0
	note_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(note_center)

	var note_pill := PanelContainer.new()
	note_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	note_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 9.0, 2.0, 9.0, 2.0))
	note_center.add_child(note_pill)

	_ambient_note_lbl = Label.new()
	_ambient_note_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if pixel_font != null:
		_ambient_note_lbl.add_theme_font_override("font", pixel_font)
	_ambient_note_lbl.add_theme_font_size_override("font_size", 5)
	_ambient_note_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	note_pill.add_child(_ambient_note_lbl)


func _refresh_ambient_note() -> void:
	if not is_instance_valid(_ambient_note_lbl):
		return
	var st := str(current_grotto_state.get("status", "empty"))
	match st:
		"creature":
			var level := clampi(int(current_grotto_state.get("level", 18)), 1, GameState.MAX_LEVEL)
			_ambient_note_lbl.text = "Lv.%d   %s" % [level, Hollow.plan(resolved_grotto_id).clue]
		"visible_item":
			_ambient_note_lbl.text = "Follow the tracks to the glowing cache."
		"hidden_item":
			_ambient_note_lbl.text = "Follow the tracks until your scanner picks up a signal."
		_:
			_ambient_note_lbl.text = "The tracks are cold. Walk outside to let the hollow recover."


func _process(delta: float) -> void:
	super._process(delta)
	if is_instance_valid(_sanctuary_visual):
		_sanctuary_visual.queue_redraw()


class _GrottoSanctuaryVisual extends Node2D:
	var owner_grotto: HiddenGrottoInterior = null

	func _draw() -> void:
		if owner_grotto == null:
			return
		var rect: Rect2 = owner_grotto.get_room_rect()
		var t: float = float(owner_grotto._anim_time)
		var theme: Dictionary = owner_grotto._theme
		var accent: Color = owner_grotto.accent_color
		var secondary: Color = owner_grotto.secondary_accent
		var moss: Color = theme["moss_color"] as Color
		var beam: Color = theme["beam_color"] as Color
		var ped: Vector2 = owner_grotto.center_pedestal_offset

		# 1. Carved basalt cliff overhang framing along north, west & east edges
		var rock_col: Color = (theme["wall_base"] as Color).darkened(0.25)
		var rock_rim: Color = (theme["wall_base"] as Color).lightened(0.18)
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 34.0), rock_col)
		draw_rect(Rect2(rect.position.x, rect.position.y, 14.0, rect.size.y), rock_col)
		draw_rect(Rect2(rect.end.x - 14.0, rect.position.y, 14.0, rect.size.y), rock_col)

		# Jagged basalt rim stones
		for i in range(8):
			var rx: float = rect.position.x + 12.0 + float(i) * ((rect.size.x - 24.0) / 8.0)
			draw_rect(Rect2(rx, rect.position.y + 26.0, 22.0, 10.0), rock_rim)

		# 2. Glowing amber veins threading through basalt walls
		var vein_pulse: float = 0.65 + 0.35 * sin(t * 3.0)
		var vein_col := Color(accent.r, accent.g, accent.b, 0.72 * vein_pulse)
		draw_line(Vector2(rect.position.x + 28.0, rect.position.y + 8.0), Vector2(rect.position.x + 48.0, rect.position.y + 32.0), vein_col, 2.0)
		draw_line(Vector2(rect.end.x - 32.0, rect.position.y + 10.0), Vector2(rect.end.x - 54.0, rect.position.y + 32.0), vein_col, 2.0)
		draw_line(Vector2(rect.position.x + 8.0, -10.0), Vector2(rect.position.x + 14.0, 22.0), vein_col, 1.5)
		draw_line(Vector2(rect.end.x - 8.0, -16.0), Vector2(rect.end.x - 14.0, 18.0), vein_col, 1.5)

		# 3. Cyan bioluminescent moss pockets framing the sanctuary floor
		var moss_pts: Array[Vector2] = [
			Vector2(rect.position.x + 26.0, rect.position.y + 44.0),
			Vector2(rect.end.x - 28.0, rect.position.y + 46.0),
			Vector2(rect.position.x + 28.0, rect.end.y - 26.0),
			Vector2(rect.end.x - 28.0, rect.end.y - 26.0),
		]
		for mp in moss_pts:
			draw_circle(mp, 9.0, Color(moss.r, moss.g, moss.b, 0.22 * vein_pulse))
			draw_circle(mp + Vector2(-2.0, 1.0), 4.0, Color(moss.r, moss.g, moss.b, 0.52))
			draw_circle(mp + Vector2(3.0, -2.0), 3.0, Color(moss.r, moss.g, moss.b, 0.44))

		# 4. Central sunlit / conduit-lit stone pedestal
		var ped_tex: Texture2D = owner_grotto.pedestal_texture
		if ped_tex != null:
			var sz: Vector2 = ped_tex.get_size()
			draw_texture(ped_tex, ped - sz * 0.5)
		else:
			draw_circle(ped + Vector2(0.0, 4.0), 26.0, Color(0.05, 0.06, 0.09, 0.55))
			draw_circle(ped + Vector2(0.0, 2.0), 22.0, (theme["floor_alt"] as Color).lightened(0.22))
			draw_arc(ped + Vector2(0.0, 2.0), 22.0, 0.0, TAU, 32, Color(secondary.r, secondary.g, secondary.b, 0.72), 1.6)
			draw_arc(ped + Vector2(0.0, 2.0), 16.0, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.58 * vein_pulse), 1.2)

		# 5. Diagonal sunlit / conduit light shaft streaming onto the central pedestal
		var shaft := PackedVector2Array([
			Vector2(ped.x - 16.0, rect.position.y),
			Vector2(ped.x + 22.0, rect.position.y),
			Vector2(ped.x + 34.0, ped.y + 18.0),
			Vector2(ped.x - 32.0, ped.y + 18.0),
		])
		draw_colored_polygon(shaft, Color(beam.r, beam.g, beam.b, beam.a * (0.82 + 0.18 * sin(t * 2.1))))
