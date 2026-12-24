class_name OverworldPickup
extends StaticBody2D

## One-time persistent overworld item ball / pickup. Removes itself immediately
## on _ready() if pickup_id is already recorded in GameState.collected_pickups.

signal picked_up(pickup_id: String, item_id: String, quantity: int)

@export var pickup_id: String = ""
@export var item_id: String = "potion"
@export var quantity: int = 1
@export var callout_font: Font


func _ready() -> void:
	if GameState.is_pickup_collected(pickup_id):
		queue_free()
		return
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("overworld_pickups"):
		add_to_group("overworld_pickups")


func interact(_player: OverworldPlayer = null) -> void:
	if GameState.is_pickup_collected(pickup_id):
		queue_free()
		return

	if not GameState.collect_pickup(pickup_id, item_id, quantity, true):
		return

	if AudioManager != null:
		AudioManager.play_jingle("item_get")
	else:
		BattleSFX.play_cue("buy", self)
	_spawn_pokemon_pickup_banner()
	picked_up.emit(pickup_id, item_id, quantity)
	queue_free()


func _spawn_pokemon_pickup_banner() -> void:
	## Authentic Pokémon Item-Found carved-bronze banner with HD-2D item sprite icon (non-blocking & queued)
	if HUDToastManager != null and HUDToastManager.has_method("show_item_obtained"):
		HUDToastManager.show_item_obtained(item_id, quantity, "found", false)
		return
