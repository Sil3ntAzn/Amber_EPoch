class_name HealingSpot
extends StaticBody2D

## Interactable healing campfire or prehistoric hot spring that restores all party HP,
## clears statuses, spawns healing VFX/SFX, and registers GameState.last_heal_point.

signal party_healed_at_spot(spot_name: String)

@export var spot_name: String = "CAMPFIRE"
@export_enum("campfire", "spring") var spot_kind: String = "campfire"
@export var respawn_offset: Vector2 = Vector2(0, 20)
@export var callout_font: Font


func _ready() -> void:
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("healing_spots"):
		add_to_group("healing_spots")


func interact(_player: OverworldPlayer = null) -> void:
	var scene_path := ""
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		scene_path = get_tree().current_scene.scene_file_path

	GameState.heal_full_party(false)
	GameState.set_last_heal_point(scene_path, global_position + respawn_offset, spot_name, true)

	_spawn_heal_vfx()
	_spawn_callout("PARTY FULLY HEALED!", Color(0.55, 0.98, 0.72))
	BattleSFX.play_heal_chime(self)
	party_healed_at_spot.emit(spot_name)


func _spawn_heal_vfx() -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 22
	p.lifetime = 0.75
	p.direction = Vector2(0.0, -1.0)
	p.spread = 65.0
	p.gravity = Vector2(0.0, -18.0)
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 58.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.5
	p.color = Color(1.0, 0.74, 0.30, 0.95) if spot_kind == "campfire" else Color(0.42, 0.94, 0.96, 0.95)
	add_child(p)
	p.emitting = true
	if get_tree() != null:
		get_tree().create_timer(p.lifetime + 0.15).timeout.connect(p.queue_free, CONNECT_ONE_SHOT)


func _spawn_callout(text: String, color: Color) -> void:
	if not is_inside_tree():
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-72, -32)
	lbl.custom_minimum_size = Vector2(144, 0)
	lbl.z_index = 40
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07))
	lbl.add_theme_constant_override("outline_size", 2)
	if callout_font != null:
		lbl.add_theme_font_override("font", callout_font)
	add_child(lbl)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 20.0, 0.90)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.90)
	tween.chain().tween_callback(lbl.queue_free)
