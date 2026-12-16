class_name HealingHub
extends Area2D

## Interactive 2D overworld healing station that registers white-out respawn coordinates,
## restores the full party, plays a healing chime + screen flash, and opens a confirmation
## dialog with optional Storage Box and Shop access.

@export var hub_name: String = "HEALING HUB"
@export var interaction_action: String = "ui_accept"
@export var prompt_offset: Vector2 = Vector2(0, -28)
@export var respawn_offset: Vector2 = Vector2(0, 24)
@export var pixel_font: Font
@export var heal_chime: AudioStream
@export var flash_color: Color = Color(1.0, 0.96, 0.80, 0.72)
@export var allow_storage_box: bool = true
@export var allow_shop: bool = false

var _prompt_label: Label
var _audio_player: AudioStreamPlayer
var _player_in_range: bool = false
var _active_confirm_popup: _HealConfirmPopup = null
var _active_child_popup: CanvasLayer = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)

	_prompt_label = Label.new()
	_prompt_label.name = "RestPromptLabel"
	_prompt_label.text = "[REST]"
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.position = prompt_offset
	_prompt_label.visible = false
	_prompt_label.z_index = 20
	_prompt_label.add_theme_font_size_override("font_size", 8)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.58))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_prompt_label.add_theme_constant_override("outline_size", 2)
	if pixel_font != null:
		_prompt_label.add_theme_font_override("font", pixel_font)
	add_child(_prompt_label)

	_audio_player = AudioStreamPlayer.new()
	_audio_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_audio_player)


func _on_body_entered(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_player_in_range = true
		_update_prompt_visibility()


func _on_body_exited(body: Node) -> void:
	if body != null and body.is_in_group("player"):
		_player_in_range = false
		_update_prompt_visibility()


func _on_area_entered(area: Area2D) -> void:
	if area != null and area.is_in_group("player"):
		_player_in_range = true
		_update_prompt_visibility()


func _on_area_exited(area: Area2D) -> void:
	if area != null and area.is_in_group("player"):
		_player_in_range = false
		_update_prompt_visibility()


func _update_prompt_visibility() -> void:
	if _prompt_label != null:
		_prompt_label.visible = _player_in_range and not _has_open_popup()


func _has_open_popup() -> bool:
	return (
		(_active_confirm_popup != null and is_instance_valid(_active_confirm_popup))
		or (_active_child_popup != null and is_instance_valid(_active_child_popup))
	)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or _has_open_popup():
		return
	if event.is_action_pressed(interaction_action):
		get_viewport().set_input_as_handled()
		interact()


func interact() -> void:
	if _has_open_popup():
		return

	# 1. Register respawn location
	var current_scene := get_tree().current_scene if get_tree() != null else null
	var scene_path: String = current_scene.scene_file_path if current_scene != null else ""
	GameState.set_last_healing_hub(scene_path, global_position + respawn_offset, hub_name)

	# 2. Heal full party
	GameState.heal_full_party(true)

	# 3. Play heal_chime or fallback BattleSFX cue
	if heal_chime != null and _audio_player != null:
		_audio_player.stream = heal_chime
		_audio_player.play()
	else:
		BattleSFX.play_heal_chime(self)

	# 4. Flash CanvasLayer (layer 80) ColorRect and show confirmation popup
	_play_heal_flash()
	_show_confirm_popup()


func _play_heal_flash() -> void:
	var flash_layer := CanvasLayer.new()
	flash_layer.name = "HealFlashLayer"
	flash_layer.layer = 80
	flash_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(flash_layer)

	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = flash_color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_layer.add_child(rect)

	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(rect, "color:a", 0.0, 0.42)
	tween.finished.connect(flash_layer.queue_free)


func _show_confirm_popup() -> void:
	var popup := _HealConfirmPopup.new()
	popup.setup(hub_name, allow_storage_box, allow_shop, pixel_font)
	popup.action_selected.connect(_on_confirm_action)
	_active_confirm_popup = popup
	add_child(popup)
	_update_prompt_visibility()


func _on_confirm_action(action_id: String) -> void:
	_active_confirm_popup = null
	match action_id:
		"storage_box":
			var box_popup := StorageBoxPopup.new()
			box_popup.pixel_font = pixel_font
			box_popup.closed.connect(_on_child_popup_closed)
			_active_child_popup = box_popup
			add_child(box_popup)
		"shop":
			var shop_popup := ShopPopup.new()
			shop_popup.pixel_font = pixel_font
			shop_popup.closed.connect(_on_child_popup_closed)
			_active_child_popup = shop_popup
			add_child(shop_popup)
		_:
			_update_prompt_visibility()


func _on_child_popup_closed() -> void:
	_active_child_popup = null
	_update_prompt_visibility()


# ==============================================================================
# Inner Confirmation Dialog (_HealConfirmPopup)
# ==============================================================================

class _HealConfirmPopup extends CanvasLayer:
	signal action_selected(action_id: String)

	var _hub_name: String = "HEALING HUB"
	var _allow_storage_box: bool = true
	var _allow_shop: bool = false
	var _font: Font = null

	func setup(hub_name_text: String, allow_box: bool, allow_shop_btn: bool, font_res: Font) -> void:
		_hub_name = hub_name_text
		_allow_storage_box = allow_box
		_allow_shop = allow_shop_btn
		_font = font_res

	func _ready() -> void:
		layer = 82
		process_mode = Node.PROCESS_MODE_ALWAYS
		_build_ui()

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_choose("ok")

	func _build_ui() -> void:
		var backdrop := ColorRect.new()
		backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
		backdrop.color = Color(0.0, 0.0, 0.0, 0.50)
		backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(backdrop)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(250, 0)
		panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.09, 0.13, 0.98), Color(0.88, 0.66, 0.20), 2, 8))
		center.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		panel.add_child(vbox)

		var heading := Label.new()
		heading.text = _hub_name.to_upper()
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.add_theme_font_size_override("font_size", 10)
		heading.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
		if _font != null:
			heading.add_theme_font_override("font", _font)
		vbox.add_child(heading)

		var content_hbox := HBoxContainer.new()
		content_hbox.add_theme_constant_override("separation", 8)
		vbox.add_child(content_hbox)

		var nurse_tex := BW2SpriteAtlas.load_tex("res://assets/portraits/nurse_joy.png")
		if nurse_tex != null:
			var por_frame := PanelContainer.new()
			por_frame.add_theme_stylebox_override("panel", _make_style(Color(0.12, 0.15, 0.22), Color(0.88, 0.66, 0.20), 1, 2))
			content_hbox.add_child(por_frame)
			var por := TextureRect.new()
			por.texture = nurse_tex
			por.custom_minimum_size = Vector2(38, 38)
			por.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			por.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			por.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			por_frame.add_child(por)

		var body := Label.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.text = "Your party has been fully restored to peak condition!\nRespawn point updated."
		body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 8)
		body.add_theme_color_override("font_color", Color(0.94, 0.95, 0.92))
		if _font != null:
			body.add_theme_font_override("font", _font)
		content_hbox.add_child(body)

		var btn_hbox := HBoxContainer.new()
		btn_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		btn_hbox.add_theme_constant_override("separation", 6)
		vbox.add_child(btn_hbox)

		var ok_btn := _make_btn("OK", Color(0.14, 0.28, 0.20), Color(0.45, 0.88, 0.62))
		ok_btn.pressed.connect(func() -> void: _choose("ok"))
		btn_hbox.add_child(ok_btn)

		if _allow_storage_box:
			var box_btn := _make_btn("STORAGE BOX", Color(0.14, 0.22, 0.34), Color(0.48, 0.76, 0.98))
			box_btn.pressed.connect(func() -> void: _choose("storage_box"))
			btn_hbox.add_child(box_btn)

		if _allow_shop:
			var shop_btn := _make_btn("SHOP", Color(0.30, 0.22, 0.10), Color(0.95, 0.76, 0.28))
			shop_btn.pressed.connect(func() -> void: _choose("shop"))
			btn_hbox.add_child(shop_btn)

		ok_btn.grab_focus()

	func _choose(action_id: String) -> void:
		action_selected.emit(action_id)
		queue_free()

	func _make_btn(text_str: String, bg: Color, border: Color) -> Button:
		var btn := Button.new()
		btn.text = text_str
		btn.add_theme_font_size_override("font_size", 8)
		if _font != null:
			btn.add_theme_font_override("font", _font)
		btn.add_theme_stylebox_override("normal", _make_style(bg, border, 1, 5))
		btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.15), border.lightened(0.15), 1, 5))
		btn.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
		return btn

	func _make_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(border_w)
		sb.set_corner_radius_all(0)
		sb.anti_aliasing = false
		sb.content_margin_left = pad
		sb.content_margin_right = pad
		sb.content_margin_top = maxi(3, pad - 2)
		sb.content_margin_bottom = maxi(3, pad - 2)
		return sb
