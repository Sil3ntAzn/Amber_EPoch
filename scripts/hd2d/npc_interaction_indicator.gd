class_name NPCInteractionIndicator
extends Node3D

## Smoothly manages floating overhead '!' / '?' quest & interaction bubbles above HD-2D NPCs.
## Automatically fades the bubble OUT (alpha -> 0.0, visible = false) the instant dialogue opens,
## and fades it back IN afterward ONLY if the quest / interaction is still unresolved!

const FADE_OUT_SPEED: float = 9.0
const FADE_IN_SPEED: float = 5.5

var indicator_node: Node3D = null
var base_y: float = 1.88
var bob_amp: float = 0.08
var bob_speed: float = 4.6
var phase: float = 0.0

var _alpha: float = 0.0
var _suppressed_by_dialogue: bool = false
var _quest_unresolved: bool = false


static func wrap_indicator(parent_3d: Node3D, glyph_node: Node3D, y_offset: float = 1.88, amp: float = 0.08, spd: float = 4.6, ph: float = 0.0) -> NPCInteractionIndicator:
	var ctrl := NPCInteractionIndicator.new()
	ctrl.name = "NPCInteractionIndicator"
	ctrl.base_y = y_offset
	ctrl.bob_amp = amp
	ctrl.bob_speed = spd
	ctrl.phase = ph
	parent_3d.add_child(ctrl)
	if is_instance_valid(glyph_node):
		if glyph_node.get_parent() != null:
			glyph_node.get_parent().remove_child(glyph_node)
		glyph_node.position = Vector3(0.0, y_offset, 0.0)
		ctrl.add_child(glyph_node)
		ctrl.indicator_node = glyph_node
	return ctrl


static func is_npc_dialogue_active(npc_node: Node, player_node: Node = null) -> bool:
	if AmberDialogueBox.is_any_dialogue_open():
		return true
	if is_instance_valid(npc_node) and npc_node.has_method("is_dialogue_open"):
		if bool(npc_node.call("is_dialogue_open")):
			return true
	if is_instance_valid(player_node):
		var locked: Variant = player_node.get("movement_locked")
		if locked is bool and (locked as bool):
			return true
	if GameState != null and GameState.is_pause_menu_open:
		return true
	return false


func update_indicator(delta: float, anim_t: float, quest_unresolved: bool, dialogue_open: bool, instant_hide: bool = false) -> bool:
	_quest_unresolved = quest_unresolved
	_suppressed_by_dialogue = dialogue_open
	var target_alpha: float = 1.0 if (quest_unresolved and not dialogue_open) else 0.0

	if dialogue_open and instant_hide:
		_alpha = 0.0
	elif target_alpha < _alpha:
		_alpha = move_toward(_alpha, 0.0, maxf(0.016, delta) * FADE_OUT_SPEED)
	elif target_alpha > _alpha:
		_alpha = move_toward(_alpha, 1.0, maxf(0.016, delta) * FADE_IN_SPEED)

	var vis := _alpha > 0.02
	if is_instance_valid(indicator_node):
		indicator_node.visible = vis
		if vis:
			indicator_node.position.y = base_y + sin(anim_t * bob_speed + phase) * bob_amp
		if indicator_node is Sprite3D:
			(indicator_node as Sprite3D).modulate.a = _alpha
		elif indicator_node is Label3D:
			var l3 := indicator_node as Label3D
			l3.modulate.a = _alpha
			l3.outline_modulate.a = _alpha
	return vis


func is_indicator_visible() -> bool:
	return is_instance_valid(indicator_node) and indicator_node.visible and _alpha > 0.02


func get_indicator_alpha() -> float:
	return _alpha
