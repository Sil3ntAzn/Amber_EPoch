class_name ResearchBoardKiosk
extends StaticBody2D

## Interactable Overworld Paleo-Tech Research Board Terminal (Sparkcrag City & Labs).
## Opens ResearchBoardPopup cleanly so players can claim Paleodex milestones, Field Bounties,
## TMs, Held Relics, and the Shiny Charm directly in the overworld.

signal board_opened(popup: ResearchBoardPopup)
signal board_closed

@export var kiosk_title: String = "VON VALENCIUS RESEARCH BOARD"
@export var accent_color: Color = Color(0.0, 0.90, 1.0)
@export var secondary_color: Color = Color(1.0, 0.69, 0.13)
@export var pixel_font: Font

var _active_player: OverworldPlayer = null
var _popup: ResearchBoardPopup = null
var _anim_t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("research_board_kiosks"):
		add_to_group("research_board_kiosks")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(26.0, 14.0)
		col.shape = shape
		add_child(col)


func _process(delta: float) -> void:
	_anim_t += delta
	queue_redraw()


func get_interact_prompt() -> String:
	return "RESEARCH BOARD"


func interact(player: OverworldPlayer = null) -> ResearchBoardPopup:
	if is_instance_valid(_popup):
		return _popup
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
	if AudioManager != null:
		AudioManager.play_sfx("pc_boot", 0.02, -1.0)

	_popup = ResearchBoardPopup.new()
	_popup.pixel_font = pixel_font
	_popup.closed.connect(_on_closed)
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		get_tree().current_scene.add_child(_popup)
	else:
		add_child(_popup)
	board_opened.emit(_popup)
	return _popup


func _on_closed() -> void:
	_popup = null
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
	_active_player = null
	board_closed.emit()


func _draw() -> void:
	var pulse := 0.55 + 0.45 * sin(_anim_t * 3.5)
	draw_rect(Rect2(-14.0, -4.0, 28.0, 10.0), Color(0.09, 0.12, 0.18, 0.98), true)
	draw_rect(Rect2(-14.0, -4.0, 28.0, 10.0), accent_color.darkened(0.25), false, 1.0)
	draw_rect(Rect2(-12.0, -24.0, 24.0, 20.0), Color(0.06, 0.10, 0.16, 0.96), true)
	draw_rect(Rect2(-12.0, -24.0, 24.0, 20.0), accent_color, false, 1.5)
	draw_rect(Rect2(-9.0, -20.0, 18.0, 3.0), secondary_color, true)
	draw_rect(Rect2(-9.0, -14.0, 14.0, 2.0), Color(accent_color.r, accent_color.g, accent_color.b, 0.65 + 0.30 * pulse), true)
	draw_rect(Rect2(-9.0, -10.0, 16.0, 2.0), Color(0.75, 0.88, 0.96, 0.72), true)
