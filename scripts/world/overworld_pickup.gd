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

	BattleSFX.play_cue("buy", self)
	_spawn_floating_notice("+%d %s!" % [quantity, item_id.replace("_", " ").to_upper()])
	picked_up.emit(pickup_id, item_id, quantity)
	queue_free()


func _spawn_floating_notice(text: String) -> void:
	var host := get_parent()
	if host == null or not is_inside_tree():
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.global_position = global_position + Vector2(-70, -28)
	lbl.custom_minimum_size = Vector2(140, 0)
	lbl.z_index = 45
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36))
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07))
	lbl.add_theme_constant_override("outline_size", 2)
	if callout_font != null:
		lbl.add_theme_font_override("font", callout_font)
	host.add_child(lbl)

	var tween := lbl.create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "global_position:y", lbl.global_position.y - 18.0, 0.90)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.90)
	tween.chain().tween_callback(lbl.queue_free)
