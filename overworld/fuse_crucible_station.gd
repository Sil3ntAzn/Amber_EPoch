class_name FuseCrucibleStation
extends StaticBody2D

## Interactable Overworld Grand Fuse Crucible / Amber Splicer Monument.
## Placed in Splice Port & Helix Atoll so players can fuse, reverse, unfuse, and pick
## fusion sprites directly in the Fusion Archipelago overworld.

signal crucible_opened(popup: FuseCruciblePopup)
signal crucible_closed

@export var station_name: String = "GRAND FUSE CRUCIBLE"
@export var accent_color: Color = Color(1.0, 0.69, 0.13)
@export var secondary_color: Color = Color(0.0, 0.90, 1.0)
@export var pixel_font: Font

var _active_player: OverworldPlayer = null
var _popup: FuseCruciblePopup = null
var _anim_t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("fuse_crucible_stations"):
		add_to_group("fuse_crucible_stations")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(28.0, 18.0)
		col.shape = shape
		add_child(col)


func _process(delta: float) -> void:
	_anim_t += delta
	queue_redraw()


func get_interact_prompt() -> String:
	return "OPEN FUSE CRUCIBLE"


func interact(player: OverworldPlayer = null) -> FuseCruciblePopup:
	if is_instance_valid(_popup):
		return _popup
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)

	if AudioManager != null:
		AudioManager.play_sfx("pc_boot", 0.02, -1.0)

	_popup = FuseCruciblePopup.new()
	_popup.pixel_font = pixel_font
	_popup.closed.connect(_on_popup_closed)
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		get_tree().current_scene.add_child(_popup)
	else:
		add_child(_popup)
	crucible_opened.emit(_popup)
	return _popup


func _on_popup_closed() -> void:
	_popup = null
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
	_active_player = null
	crucible_closed.emit()


func _draw() -> void:
	var pulse := 0.55 + 0.45 * sin(_anim_t * 4.2)
	# Dual-core basalt-titanium splicer dais
	draw_rect(Rect2(-16.0, -6.0, 32.0, 14.0), Color(0.08, 0.11, 0.17, 0.98), true)
	draw_rect(Rect2(-16.0, -6.0, 32.0, 14.0), accent_color, false, 1.5)
	# Twin glowing DNA helix chambers
	draw_rect(Rect2(-11.0, -24.0, 8.0, 18.0), Color(0.10, 0.22, 0.30, 0.90), true)
	draw_rect(Rect2(-11.0, -24.0, 8.0, 18.0), secondary_color, false, 1.0)
	draw_rect(Rect2(3.0, -24.0, 8.0, 18.0), Color(0.26, 0.16, 0.06, 0.90), true)
	draw_rect(Rect2(3.0, -24.0, 8.0, 18.0), accent_color, false, 1.0)
	# Pulsing central splice bridge
	draw_line(Vector2(-3.0, -15.0), Vector2(3.0, -15.0), Color(1.0, 0.92, 0.45, 0.70 + 0.30 * pulse), 2.0)
	draw_circle(Vector2(0.0, -15.0), 3.0 + pulse * 1.2, Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.35 + 0.30 * pulse))
