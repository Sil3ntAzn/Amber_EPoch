class_name AmberBoxTerminal
extends StaticBody2D

## Interactable AmberBox PC terminal that launches StorageBoxPopup backed by
## GameState's deep-copied deposit_to_box(), withdraw_from_box(), and swap_party_and_box().

signal terminal_opened
signal terminal_closed

@export var terminal_name: String = "AMBERBOX TERMINAL"
@export var pixel_font: Font

var _active_popup: StorageBoxPopup = null
var _prompt_layer: CanvasLayer = null
var _interacting_player: OverworldPlayer = null


func _ready() -> void:
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("amber_box_terminals"):
		add_to_group("amber_box_terminals")


func interact(player: OverworldPlayer = null) -> void:
	if is_instance_valid(_active_popup) or is_instance_valid(_prompt_layer):
		return
	_interacting_player = player
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(true)

	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		_launch_storage_popup()
		return

	if AudioManager != null:
		AudioManager.play_world_sfx("pc_boot")
	var dlg := DialogueDatabase.get_dialogue("medbay_amberbox_pc")
	var pc_lines: PackedStringArray = dlg.get("lines", PackedStringArray(["Booted up the AmberBox Storage System! Access your stored creatures and party?"])) as PackedStringArray
	var boot_txt := str(pc_lines[0]) if not pc_lines.is_empty() else "Booted up the AmberBox Storage System! Access your stored creatures and party?"

	_prompt_layer = CanvasLayer.new()
	_prompt_layer.name = "AmberBoxBootPromptLayer"
	_prompt_layer.layer = 66
	add_child(_prompt_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(18.0, 158.0)
	panel.size = Vector2(348.0, 72.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.12, 0.96)
	sb.border_color = Color("#C89B4B")
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", sb)
	_prompt_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "AMBERBOX PC"
	if pixel_font != null:
		hdr.add_theme_font_override("font", pixel_font)
	hdr.add_theme_font_size_override("font_size", 7)
	hdr.add_theme_color_override("font_color", Color("#FFB84D"))
	vb.add_child(hdr)

	var body := Label.new()
	body.text = boot_txt
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if pixel_font != null:
		body.add_theme_font_override("font", pixel_font)
	body.add_theme_font_size_override("font_size", 6)
	body.add_theme_color_override("font_color", Color("#F5EFE6"))
	vb.add_child(body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)

	var open_btn := _make_pc_btn("ACCESS AMBERBOX", Color("#FFB84D"))
	var cancel_btn := _make_pc_btn("LOG OFF", Color(0.62, 0.66, 0.72))
	row.add_child(open_btn)
	row.add_child(cancel_btn)
	open_btn.call_deferred("grab_focus")

	open_btn.pressed.connect(func() -> void:
		if is_instance_valid(_prompt_layer):
			_prompt_layer.queue_free()
			_prompt_layer = null
		_launch_storage_popup()
	)
	cancel_btn.pressed.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_ui_sfx("cancel")
		if is_instance_valid(_prompt_layer):
			_prompt_layer.queue_free()
			_prompt_layer = null
		_on_popup_closed()
	)


func _make_pc_btn(txt: String, border_col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if pixel_font != null:
		b.add_theme_font_override("font", pixel_font)
	b.add_theme_font_size_override("font_size", 6)
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0.11, 0.13, 0.18, 0.96)
	nsb.border_color = border_col.darkened(0.25)
	nsb.set_border_width_all(1)
	nsb.set_content_margin_all(4)
	nsb.anti_aliasing = false
	var fsb := nsb.duplicate() as StyleBoxFlat
	fsb.bg_color = Color(0.18, 0.16, 0.12, 0.98)
	fsb.border_color = border_col
	b.add_theme_stylebox_override("normal", nsb)
	b.add_theme_stylebox_override("hover", fsb)
	b.add_theme_stylebox_override("focus", fsb)
	b.add_theme_color_override("font_color", Color("#F5EFE6"))
	return b


func _launch_storage_popup() -> void:
	BattleSFX.play_cue("confirm", self)
	var popup := StorageBoxPopup.new()
	popup.pixel_font = pixel_font
	popup.closed.connect(_on_popup_closed)
	_active_popup = popup
	add_child(popup)
	terminal_opened.emit()


func _on_popup_closed() -> void:
	_active_popup = null
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(false)
		_interacting_player = null
	terminal_closed.emit()


func deposit_to_box(party_index: int, auto_save: bool = true) -> bool:
	return GameState.deposit_to_box(party_index, auto_save)


func withdraw_from_box(box_index: int, auto_save: bool = true) -> bool:
	return GameState.withdraw_from_box(box_index, auto_save)


func swap_party_and_box(party_index: int, box_index: int, auto_save: bool = true) -> bool:
	return GameState.swap_party_and_box(party_index, box_index, auto_save)
