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
	# Soft ground contact shadow
	var sh_pts := PackedVector2Array()
	for i in range(16):
		var a := float(i) * TAU / 16.0
		sh_pts.append(Vector2(cos(a) * 15.0, 5.0 + sin(a) * 4.0))
	draw_colored_polygon(sh_pts, Color(0.02, 0.03, 0.06, 0.36))
	# Twin carved basalt posts with aged-bronze brackets
	draw_rect(Rect2(-12.0, -4.0, 4.0, 9.0), Color("#2A2C34"), true)
	draw_rect(Rect2(8.0, -4.0, 4.0, 9.0), Color("#2A2C34"), true)
	draw_rect(Rect2(-13.0, -5.0, 26.0, 3.0), Color("#8C6239"), true)
	# Main carved-basalt (#1A1B20) & aged-bronze (#8C6239) noticeboard frame
	draw_rect(Rect2(-15.0, -25.0, 30.0, 21.0), Color("#4A321D"), true)
	draw_rect(Rect2(-14.0, -24.0, 28.0, 19.0), Color("#8C6239"), true)
	draw_rect(Rect2(-12.0, -22.0, 24.0, 15.0), Color("#1A1B20"), true)
	# Beveled bronze roof eaves cap + amber crest jewel
	draw_rect(Rect2(-16.0, -27.0, 32.0, 3.0), Color("#634427"), true)
	draw_rect(Rect2(-15.0, -27.0, 30.0, 1.0), Color("#B8844A"), true)
	draw_rect(Rect2(-2.0, -26.0, 4.0, 2.0), Color(0.957, 0.635, 0.212, 0.72 + 0.28 * pulse), true)
	# Warm amber corner rivets (#F4A236)
	for rv in [Vector2(-13.0, -23.0), Vector2(12.0, -23.0), Vector2(-13.0, -6.0), Vector2(12.0, -6.0)]:
		draw_rect(Rect2(rv, Vector2(1.0, 1.0)), Color("#F4A236"), true)
	# Three pinned parchment expedition flyers / quest notices
	draw_rect(Rect2(-10.0, -20.0, 7.0, 9.0), Color("#E8D6B0"), true)
	draw_rect(Rect2(-9.0, -18.0, 5.0, 1.0), Color("#8C6239"), true)
	draw_rect(Rect2(-9.0, -15.0, 4.0, 1.0), Color("#4A3828"), true)
	draw_rect(Rect2(-1.0, -20.0, 8.0, 10.0), Color("#F2E2BF"), true)
	draw_rect(Rect2(0.0, -19.0, 6.0, 2.0), Color("#D4632A"), true)
	draw_rect(Rect2(0.0, -15.0, 5.0, 1.0), Color("#4A3828"), true)
	draw_rect(Rect2(0.0, -13.0, 4.0, 1.0), Color("#4A3828"), true)
	draw_rect(Rect2(8.0, -19.0, 3.0, 8.0), Color("#DEC89B"), true)
	draw_rect(Rect2(8.0, -18.0, 3.0, 1.0), Color("#F4A236"), true)
