class_name FadeTransition
extends CanvasLayer

## Smooth Fullscreen Fade-to-Black Transition (res://ui/fade_transition.tscn).
## Used by BedInteractable rest sequences, time-of-day transitions, and interior warps.

signal faded_to_black
signal faded_from_black

const SCENE_PATH: String = "res://ui/fade_transition.tscn"

@export var fade_color: Color = Color(0.02, 0.025, 0.055, 1.0)

@onready var overlay: ColorRect = get_node_or_null("FadeOverlay") as ColorRect


func _ready() -> void:
	layer = 96
	_ensure_overlay()
	overlay.color = Color(fade_color.r, fade_color.g, fade_color.b, 0.0)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ensure_overlay() -> void:
	if overlay == null:
		overlay = ColorRect.new()
		overlay.name = "FadeOverlay"
		overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(overlay)


func set_black_immediate() -> void:
	_ensure_overlay()
	overlay.color = Color(fade_color.r, fade_color.g, fade_color.b, 1.0)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP


func set_clear_immediate() -> void:
	_ensure_overlay()
	overlay.color = Color(fade_color.r, fade_color.g, fade_color.b, 0.0)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func fade_to_black(duration_sec: float = 0.42) -> void:
	_ensure_overlay()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	if duration_sec <= 0.0 or not is_inside_tree():
		overlay.color.a = 1.0
		faded_to_black.emit()
		return
	var tw := create_tween()
	tw.tween_property(overlay, "color:a", 1.0, duration_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	faded_to_black.emit()


func fade_from_black(duration_sec: float = 0.42) -> void:
	_ensure_overlay()
	if duration_sec <= 0.0 or not is_inside_tree():
		overlay.color.a = 0.0
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		faded_from_black.emit()
		return
	var tw := create_tween()
	tw.tween_property(overlay, "color:a", 0.0, duration_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	faded_from_black.emit()


static func instantiate_in(host: Node) -> FadeTransition:
	var inst: FadeTransition = null
	if ResourceLoader.exists(SCENE_PATH):
		var ps := load(SCENE_PATH) as PackedScene
		if ps != null:
			inst = ps.instantiate() as FadeTransition
	if inst == null:
		inst = FadeTransition.new()
	if host != null:
		host.add_child(inst)
	return inst
