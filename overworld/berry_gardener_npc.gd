class_name BerryGardenerNPC
extends StaticBody2D

## Friendly Paleo-Botanist / Gardener NPC (Gardener Tala in Basalt Haven)
## who gifts the Amber-Gourd Pail Key Item (+ starter Oran-Sap Berries) on first talk
## so players can plant, water, double growth speed, and boost Berry Tree yields!

signal pail_gifted(npc_name: String)

@export var gardener_name: String = "Gardener Tala"
@export var facing_dir: Vector2 = Vector2.DOWN
@export var pixel_font: Font

var _banner_layer: CanvasLayer = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("berry_gardeners"):
		add_to_group("berry_gardeners")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(14.0, 12.0)
		col.shape = rect
		add_child(col)


func should_show_gift_cue() -> bool:
	return GameState != null and not GameState.has_amber_gourd_pail()


func interact(_player: OverworldPlayer = null) -> void:
	if GameState == null:
		return
	if not GameState.has_amber_gourd_pail():
		GameState.grant_amber_gourd_pail(false)
		GameState.bag["oran_sap_berry"] = int(GameState.bag.get("oran_sap_berry", 0)) + 2
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		pail_gifted.emit(gardener_name)
		_show_dialogue(
			gardener_name.to_upper(),
			"Take this Amber-Gourd Pail and 2 Oran-Sap Berries! Plant Berries in soft loamy soil and water them to double growth speed & bonus yield!"
		)
	else:
		if AudioManager != null:
			AudioManager.play_ui_sfx("dialogue")
		_show_dialogue(
			gardener_name.to_upper(),
			"Careful when shaking ripe Berry Trees more than once—wild canopy creatures love guarding the biggest clusters!"
		)


func _show_dialogue(speaker: String, text: String) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 78
	add_child(_banner_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(22.0, 174.0)
	panel.size = Vector2(340.0, 54.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.10, 0.94)
	sb.border_color = Color(0.46, 0.86, 0.42)
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_banner_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var s_lbl := Label.new()
	s_lbl.text = speaker
	s_lbl.add_theme_font_size_override("font_size", 7)
	s_lbl.add_theme_color_override("font_color", Color(0.52, 0.94, 0.56))
	vb.add_child(s_lbl)

	var b_lbl := Label.new()
	b_lbl.text = text
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.add_theme_font_size_override("font_size", 7)
	b_lbl.add_theme_color_override("font_color", Color(0.97, 0.96, 0.90))
	vb.add_child(b_lbl)

	var tw := create_tween()
	tw.tween_interval(3.4)
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_banner_layer):
			_banner_layer.queue_free()
	)
