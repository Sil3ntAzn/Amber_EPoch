class_name AmberBoxTerminal
extends StaticBody2D

## Interactable AmberBox PC terminal that launches StorageBoxPopup backed by
## GameState's deep-copied deposit_to_box(), withdraw_from_box(), and swap_party_and_box().

signal terminal_opened
signal terminal_closed

@export var terminal_name: String = "AMBERBOX TERMINAL"
@export var pixel_font: Font

var _active_popup: StorageBoxPopup = null
var _interacting_player: OverworldPlayer = null


func _ready() -> void:
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("amber_box_terminals"):
		add_to_group("amber_box_terminals")


func interact(player: OverworldPlayer = null) -> void:
	if is_instance_valid(_active_popup):
		return
	_interacting_player = player
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(true)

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
