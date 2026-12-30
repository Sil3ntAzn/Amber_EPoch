class_name ExpeditionHubNpc
extends StaticBody2D

## Interactable Paleo-Tech Deep-Core Expedition Scout / Terminal.
## Lets players launch solo 4-Floor Deep-Core Expeditions directly from the overworld
## (Amberlink Hub, Primordial Shelf, and Splice Port) via ExpeditionDraftPopup -> ExpeditionMapPopup.

signal expedition_opened(manager: ExpeditionManager)
signal expedition_closed

@export var npc_name: String = "Deep-Core Scout Rhea"
@export var accent_color: Color = Color(0.0, 0.90, 1.0)
@export var secondary_color: Color = Color(1.0, 0.69, 0.13)
@export var pixel_font: Font

var _active_player: OverworldPlayer = null
var _manager: ExpeditionManager = null
var _draft_popup: ExpeditionDraftPopup = null
var _map_popup: ExpeditionMapPopup = null
var _anim_t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("expedition_hubs"):
		add_to_group("expedition_hubs")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(22.0, 16.0)
		col.shape = shape
		add_child(col)


func _process(delta: float) -> void:
	_anim_t += delta
	queue_redraw()


func get_interact_prompt() -> String:
	return "DEEP-CORE EXPEDITION"


func interact(player: OverworldPlayer = null) -> ExpeditionDraftPopup:
	if is_instance_valid(_draft_popup) or is_instance_valid(_map_popup):
		return _draft_popup
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)

	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -1.0)

	if _manager == null:
		_manager = ExpeditionManager.new()
	_manager.begin_expedition()

	_draft_popup = ExpeditionDraftPopup.new(_manager)
	_draft_popup.pixel_font = pixel_font
	_draft_popup.draft_completed.connect(_on_draft_completed)
	_draft_popup.cancelled.connect(_on_expedition_closed)
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		get_tree().current_scene.add_child(_draft_popup)
	else:
		add_child(_draft_popup)
	expedition_opened.emit(_manager)
	return _draft_popup


func _on_draft_completed(_squad: Array) -> void:
	_draft_popup = null
	_map_popup = ExpeditionMapPopup.new(_manager)
	_map_popup.pixel_font = pixel_font
	_map_popup.expedition_aborted.connect(_on_expedition_closed)
	_map_popup.node_battle_requested.connect(_on_node_battle_requested)
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		get_tree().current_scene.add_child(_map_popup)
	else:
		add_child(_map_popup)


func _on_node_battle_requested(_node: Dictionary, battle_context: Dictionary) -> void:
	if battle_context.is_empty():
		return
	var p := _active_player
	if is_instance_valid(_map_popup):
		_map_popup.queue_free()
		_map_popup = null
	if is_instance_valid(p):
		p.set_movement_locked(false)
	_active_player = null
	if GameState != null:
		if _manager != null and not _manager.rental_squad.is_empty():
			if GameState.tower_party_backup.is_empty():
				GameState.tower_party_backup = GameState.party.duplicate(true)
			GameState.is_tower_run_active = true
			GameState.party = _manager.rental_squad.duplicate(true)
		var ctx := battle_context.duplicate(true)
		ctx["is_simulated_bout"] = true
		ctx["is_battle_tower"] = true
		if is_inside_tree() and get_tree() != null and is_instance_valid(get_tree().current_scene):
			var cur_path := str(get_tree().current_scene.scene_file_path)
			var p_pos := p.global_position if is_instance_valid(p) else Vector2.ZERO
			var p_dir: Vector2 = p.facing_dir if is_instance_valid(p) else Vector2.DOWN
			if not cur_path.is_empty():
				GameState.snapshot_overworld_return_state(cur_path, p_pos, p_dir)
		GameState.pending_battle_context = ctx
		if is_inside_tree() and get_tree() != null and ResourceLoader.exists("res://scenes/arena_battle.tscn"):
			get_tree().change_scene_to_file("res://scenes/arena_battle.tscn")


func _on_expedition_closed() -> void:
	_draft_popup = null
	_map_popup = null
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
	_active_player = null
	expedition_closed.emit()


func _draw() -> void:
	var pulse := 0.55 + 0.45 * sin(_anim_t * 3.8)
	# Basalt-titanium console plinth
	draw_rect(Rect2(-12.0, -4.0, 24.0, 12.0), Color(0.11, 0.14, 0.21, 0.96), true)
	draw_rect(Rect2(-12.0, -4.0, 24.0, 12.0), accent_color.darkened(0.20), false, 1.0)
	# Floating holographic raid beacon
	draw_circle(Vector2(0.0, -14.0), 7.5 + pulse * 1.4, Color(accent_color.r, accent_color.g, accent_color.b, 0.22 + 0.16 * pulse))
	draw_arc(Vector2(0.0, -14.0), 6.5, 0.0, TAU, 16, Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.88), 1.5, false)
	# Scout sprite silhouette beside beacon
	draw_rect(Rect2(-5.0, -12.0, 10.0, 12.0), Color(0.18, 0.30, 0.44), true)
	draw_rect(Rect2(-4.0, -19.0, 8.0, 7.0), Color(0.95, 0.80, 0.66), true)
	draw_rect(Rect2(-5.0, -21.0, 10.0, 3.0), secondary_color, true)
