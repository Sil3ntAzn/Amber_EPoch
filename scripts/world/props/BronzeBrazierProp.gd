class_name BronzeBrazierProp
extends StaticBody2D

## Carved-Bronze Flickering Brazier Exterior / Interior Prop
## (res://scripts/world/props/BronzeBrazierProp.gd).
## Enforces TEXTURE_FILTER_NEAREST and integer-snapped positioning.

@export var flame_color_outer: Color = Color("#E85D1A")
@export var flame_color_inner: Color = Color("#FFBE3B")
@export var flame_color_core: Color = Color("#FFFCE0")

var _t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shp := RectangleShape2D.new()
		shp.size = Vector2(14, 10)
		col.shape = shp
		add_child(col)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var fl := int(floor(_t * 8.0)) % 2
	# Ground contact shadow
	draw_rect(Rect2(-9, 3, 18, 5), Color(0, 0, 0, 0.36), true)
	# Carved basalt & aged-bronze pedestal bowl
	draw_rect(Rect2(-7, -2, 14, 7), Color("#26201D"), true)
	draw_rect(Rect2(-9, -9, 18, 8), Color("#5E4326"), true)
	draw_rect(Rect2(-9, -9, 18, 8), Color("#C8964E"), false, 1.0)
	draw_rect(Rect2(-6, -8, 12, 2), Color("#FFBE3B"), true)
	# Pixel-stepped flame tongues
	draw_rect(Rect2(-6, -18 - fl, 12, 10 + fl), flame_color_outer, true)
	draw_rect(Rect2(-4, -21 + fl, 8, 11), flame_color_inner, true)
	draw_rect(Rect2(-2, -17, 4, 6), flame_color_core, true)
