class_name ConduitFerryTerminal
extends StaticBody2D

## Gen 5 Paleo-Tech Conduit Ferry / Skyrail Terminal (res://overworld/conduit_ferry_terminal.gd).
## Placed on The Primordial Shelf (and reciprocally at Splice Port) to unlock transit into
## the Post-Game Second Region: The Fusion Archipelago once GameState.is_prime_sovereign == true.

signal transit_blocked(reason: String)
signal transit_departed(destination_zone_id: String, destination_scene_path: String)

@export_group("Transit Configuration")
@export var terminal_name: String = "CONDUIT SKYRAIL — SPLICE PORT FERRY"
@export var destination_zone_id: String = "splice_port"
@export_file("*.tscn") var destination_scene_path: String = "res://scenes/overworld/fusion_splice_port.tscn"
@export var destination_spawn_id: String = "SplicePortSpawn"
@export var requires_prime_sovereign: bool = true
@export var perform_scene_change: bool = true
@export var pixel_font: Font

var _anim_t: float = 0.0
var _toast_layer: CanvasLayer = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(36.0, 20.0)
		col.shape = shape
		add_child(col)


func _exit_tree() -> void:
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()


func _process(delta: float) -> void:
	_anim_t += delta
	queue_redraw()


func is_unlocked() -> bool:
	if not requires_prime_sovereign:
		return true
	return GameState.is_fusion_region_unlocked()


func interact(player_node: OverworldPlayer = null) -> Dictionary:
	if not is_unlocked():
		var msg := "SKYRAIL LOCKED — Defeat Champion Rory at the Epoch Citadel to unlock transit to Splice Port!"
		_show_notice("CONDUIT SKYRAIL", msg, Color(1.0, 0.44, 0.36))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
		transit_blocked.emit("requires_prime_sovereign")
		return { "ok": false, "reason": "requires_prime_sovereign", "notice": msg }

	GameState.unlock_fusion_region(false)
	GameState.mark_zone_visited(destination_zone_id, true, false)
	if AudioManager != null:
		AudioManager.play_sfx("door_slide", 0.02, -1.0)
		AudioManager.play_jingle("item_get")

	transit_departed.emit(destination_zone_id, destination_scene_path)

	if is_instance_valid(player_node):
		player_node.set_movement_locked(true)

	if perform_scene_change and not destination_scene_path.is_empty():
		await GameState.transition_to_scene(destination_scene_path, destination_spawn_id, 0.28)
	elif is_instance_valid(player_node):
		player_node.set_movement_locked(false)

	return {
		"ok": true,
		"destination_zone_id": destination_zone_id,
		"destination_scene_path": destination_scene_path,
		"destination_spawn_id": destination_spawn_id,
	}


func _show_notice(title: String, body: String, border: Color) -> void:
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 66
	add_child(_toast_layer)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.position = Vector2(18.0, 178.0)
	panel.size = Vector2(348.0, 50.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 6.0, 8.0, 6.0))
	_toast_layer.add_child(panel)

	var fnt := pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font()
	var vbox := VBoxContainer.new()
	panel.add_child(vbox)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 7)
	t.add_theme_color_override("font_color", border)
	if fnt != null:
		t.add_theme_font_override("font", fnt)
	vbox.add_child(t)

	var b := Label.new()
	b.text = body
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 7)
	b.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	if fnt != null:
		b.add_theme_font_override("font", fnt)
	vbox.add_child(b)

	if is_inside_tree() and is_instance_valid(_toast_layer):
		var toast_ref := _toast_layer
		var close_toast := func() -> void:
			if is_instance_valid(toast_ref):
				toast_ref.queue_free()
			if _toast_layer == toast_ref:
				_toast_layer = null
		var t_tw := _toast_layer.create_tween()
		t_tw.tween_interval(4.2)
		t_tw.tween_property(panel, "modulate:a", 0.0, 0.28)
		t_tw.tween_callback(close_toast)
		HD2DDialogueBox.attach_dismiss_on_confirm(toast_ref, t_tw, close_toast)


func _draw() -> void:
	var unlocked := is_unlocked()
	var pulse := 0.55 + 0.45 * sin(_anim_t * 4.0)
	var beacon_col := Color("#F4A236") if unlocked else Color("#D44A3A")

	# Soft ground contact shadow
	draw_rect(Rect2(-14.0, 5.0, 28.0, 4.0), Color(0.02, 0.03, 0.06, 0.36))
	# Carved-basalt & aged-bronze harbor ferry boarding pedestal
	draw_rect(Rect2(-14.0, -14.0, 28.0, 20.0), Color("#4A321D"))
	draw_rect(Rect2(-13.0, -13.0, 26.0, 18.0), Color("#8C6239"))
	draw_rect(Rect2(-11.0, -11.0, 22.0, 14.0), Color("#1A1B20"))
	# Corner amber rivets & schedule indicator bars
	for rv in [Vector2(-12.0, -12.0), Vector2(11.0, -12.0), Vector2(-12.0, 3.0), Vector2(11.0, 3.0)]:
		draw_rect(Rect2(rv, Vector2(1.0, 1.0)), Color("#F4A236"))
	draw_rect(Rect2(-9.0, -8.0, 18.0, 2.0), Color(beacon_col.r, beacon_col.g, beacon_col.b, 0.65 + 0.35 * pulse))
	draw_rect(Rect2(-9.0, -4.0, 13.0, 1.5), Color("#F6E9CE"))
	draw_rect(Rect2(-9.0, -1.0, 15.0, 1.5), Color("#B8986E"))
	# Top lantern housing & warm beacon jewel
	draw_rect(Rect2(-4.0, -18.0, 8.0, 4.0), Color("#8C6239"))
	draw_circle(Vector2(0.0, -16.0), 2.6, Color(beacon_col.r, beacon_col.g, beacon_col.b, 0.72 + 0.28 * pulse))
