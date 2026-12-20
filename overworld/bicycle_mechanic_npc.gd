class_name BicycleMechanicNPC
extends StaticBody2D

## Friendly Paleo-Cyclist / Bike Mechanic standing near Basalt Haven's north lane.
## Awards the Folding Paleo-Bicycle Key Item early so players can zip across routes
## at 1.7x speed ([B] to toggle outdoors, [Space] to Acro Hop!).

signal bicycle_gifted

@export var npc_id: String = "basalt_bike_mechanic"
@export var mechanic_name: String = "Mechanic Kip"
@export var facing_dir: Vector2 = Vector2.DOWN
@export var pixel_font: Font

var char_sprite: BW2CharacterSprite = null
var _dlg_layer: CanvasLayer = null
var _dlg_label: Label = null
var _dlg_lines: PackedStringArray = PackedStringArray()
var _dlg_idx: int = 0
var _dlg_active: bool = false
var _active_player: OverworldPlayer = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 4
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("bicycle_mechanics"):
		add_to_group("bicycle_mechanics")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14.0, 12.0)
		col.shape = sh
		add_child(col)

	char_sprite = BW2CharacterSprite.new()
	char_sprite.name = "MechanicCharacterSprite"
	char_sprite.target_height_px = 28.0
	add_child(char_sprite)
	if not char_sprite.set_character_role("ranger"):
		char_sprite.set_character_role("scout_male")
	char_sprite.set_facing_dir(facing_dir)


func should_show_gift_cue() -> bool:
	return GameState != null and not GameState.has_bicycle()


func interact(player: OverworldPlayer = null) -> Dictionary:
	_active_player = player
	if is_instance_valid(player) and is_instance_valid(char_sprite):
		var d := player.global_position - global_position
		if d.length_squared() > 1.0:
			facing_dir = d.normalized()
			char_sprite.set_facing_dir(facing_dir)

	var gifted := false
	var lines: PackedStringArray
	if GameState != null and not GameState.has_bicycle():
		GameState.grant_bicycle(false)
		gifted = true
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		lines = PackedStringArray([
			"Heading out across Route 1? The Triassic Basin trails stretch for miles—take my folding PALEO-BICYCLE!",
			"Received the PALEO-BICYCLE! It's tucked right into your Key Items pocket.",
			"Press [B] anytime outdoors to mount or dismount, and tap [SPACE] while riding for a snappy Acro Hop!",
		])
	else:
		if AudioManager != null:
			AudioManager.play_ui_sfx("confirm")
		lines = PackedStringArray([
			"Tap [B] outdoors to hop on your Paleo-Bicycle, and hit [SPACE] to bunny-hop over rough terrain!",
			"Just remember Prof. Von Valencius's rule—no cycling indoors!",
		])

	if gifted:
		bicycle_gifted.emit()
	_open_dialogue(lines)
	return { "ok": true, "gifted_bicycle": gifted, "lines": lines }


func _open_dialogue(lines: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	_close_dialogue()
	_dlg_lines = lines
	_dlg_idx = 0
	_dlg_active = true
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)

	_dlg_layer = CanvasLayer.new()
	_dlg_layer.name = "BikeMechanicDialogueLayer"
	_dlg_layer.layer = 66
	add_child(_dlg_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(14.0, 174.0)
	panel.size = Vector2(356.0, 56.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.086, 0.122, 0.96)
	sb.border_color = Color("#C89B4B")
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_dlg_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var sp := Label.new()
	sp.text = mechanic_name.to_upper()
	var f := pixel_font if pixel_font != null else HD2DMenuIcons.get_display_font()
	if f != null:
		sp.add_theme_font_override("font", f)
	sp.add_theme_font_size_override("font_size", 7)
	sp.add_theme_color_override("font_color", Color("#FFB84D"))
	vb.add_child(sp)

	_dlg_label = Label.new()
	_dlg_label.text = _dlg_lines[0] if not _dlg_lines.is_empty() else ""
	_dlg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if f != null:
		_dlg_label.add_theme_font_override("font", f)
	_dlg_label.add_theme_font_size_override("font_size", 6)
	_dlg_label.add_theme_color_override("font_color", Color("#F5EFE6"))
	vb.add_child(_dlg_label)


func _unhandled_input(event: InputEvent) -> void:
	if not _dlg_active:
		return
	var adv := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
	if not adv and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
			adv = true
	if not adv:
		return
	get_viewport().set_input_as_handled()
	_dlg_idx += 1
	if _dlg_idx >= _dlg_lines.size():
		_close_dialogue()
		return
	if is_instance_valid(_dlg_label):
		_dlg_label.text = _dlg_lines[_dlg_idx]
	if AudioManager != null:
		AudioManager.play_ui_sfx("dialogue")


func _close_dialogue() -> void:
	_dlg_active = false
	if is_instance_valid(_dlg_layer):
		_dlg_layer.queue_free()
		_dlg_layer = null
	_dlg_label = null
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null
