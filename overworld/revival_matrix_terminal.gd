class_name RevivalMatrixTerminal
extends StaticBody2D

## Interactable Fossil Revival Matrix Chamber for Professor Von Valencius's Lab.
## Renders an animated storm-glass containment tube with rising amber bubbles & cyan
## scanline that intensifies whenever the player holds at least 1 unrevived fossil.
## Implements interact(player) to launch FossilRevivalPopup.

signal terminal_opened
signal terminal_closed
signal fossil_revived_at_terminal(result: Dictionary)

@export var terminal_name: String = "FOSSIL REVIVAL MATRIX"
@export var pixel_font: Font

var lab_name := "PROF. VON VALENCIUS'S LAB"
var active_popup: FossilRevivalPopup = null

var _interacting_player: OverworldPlayer = null
var _t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("revival_matrix_terminals"):
		add_to_group("revival_matrix_terminals")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(48.0, 26.0)
		col.shape = shape
		add_child(col)


func has_ready_fossils() -> bool:
	return not GameState.get_owned_fossil_item_ids().is_empty()


func interact(player: OverworldPlayer = null) -> void:
	if is_instance_valid(active_popup):
		return
	_interacting_player = player
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(true)

	BattleSFX.play_cue("door_slide", self)
	var popup := FossilRevivalPopup.new(pixel_font)
	popup.lab_name = lab_name
	popup.revival_completed.connect(func(res: Dictionary) -> void: fossil_revived_at_terminal.emit(res))
	popup.closed.connect(_on_popup_closed)
	active_popup = popup
	add_child(popup)
	terminal_opened.emit()


func _on_popup_closed() -> void:
	active_popup = null
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(false)
		_interacting_player = null
	terminal_closed.emit()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var ready_boost := 1.0 if has_ready_fossils() else 0.42
	var pulse := (0.62 + 0.38 * sin(_t * (5.2 if has_ready_fossils() else 2.6))) * ready_boost
	var amber := Color(1.0, 0.72, 0.22)
	var cyan := Color(0.18, 0.92, 1.0)

	# Ground shadow & basalt-titanium pedestal base
	draw_circle(Vector2(0.0, 8.0), 15.0, Color(0.02, 0.03, 0.06, 0.38))
	draw_rect(Rect2(-14.0, -4.0, 28.0, 12.0), Color(0.24, 0.28, 0.36))
	draw_rect(Rect2(-12.0, -2.0, 24.0, 2.5), Color(amber.r, amber.g, amber.b, 0.45 + 0.55 * pulse))

	# Storm-glass containment tube body
	draw_rect(Rect2(-10.0, -30.0, 20.0, 26.0), Color(0.06, 0.14, 0.22).lerp(amber, 0.20 * pulse))
	draw_rect(Rect2(-10.0, -30.0, 20.0, 26.0), Color(cyan.r, cyan.g, cyan.b, 0.55 + 0.35 * pulse), false, 1.2)
	# Upper cap + emitter ring
	draw_rect(Rect2(-12.0, -33.0, 24.0, 4.0), Color(0.50, 0.56, 0.68))

	# Rising amber bubbles inside the containment chamber
	for i in range(4):
		var phase := fmod(_t * (0.75 + float(i) * 0.18) + float(i) * 0.27, 1.0)
		var bx := -5.5 + float(i) * 3.6 + sin(_t * 3.0 + float(i)) * 1.2
		var by := lerpf(-6.0, -28.0, phase)
		draw_circle(Vector2(bx, by), 1.6, Color(amber.r, amber.g, amber.b, (1.0 - phase) * (0.60 + 0.40 * ready_boost)))

	# Vertical sweeping cyan scanner line
	var scan_y := lerpf(-28.0, -6.0, 0.5 + 0.5 * sin(_t * (3.6 if has_ready_fossils() else 1.8)))
	draw_line(Vector2(-9.0, scan_y), Vector2(9.0, scan_y), Color(cyan.r, cyan.g, cyan.b, 0.65 + 0.35 * pulse), 1.5)
