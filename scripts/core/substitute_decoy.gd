class_name SubstituteDecoy
extends Area2D

signal hp_changed(current_hp: int, max_hp: int)
signal destroyed

var owner_battler: ArenaBattler = null
var hp: int = 1
var max_hp: int = 1

var _hit_flash: float = 0.0
var _shake_offset: Vector2 = Vector2.ZERO
var _is_destroyed: bool = false


func setup(caster: ArenaBattler, decoy_hp: int, spawn_pos: Vector2, decoy_max_hp: int = -1) -> void:
	owner_battler = caster
	hp = maxi(1, decoy_hp)
	max_hp = maxi(hp, decoy_max_hp if decoy_max_hp > 0 else hp)
	global_position = spawn_pos

	# Match collision/group setup so projectiles and melee hitboxes can detect it
	add_to_group("substitute_decoys")
	if is_instance_valid(caster):
		if caster.is_in_group("player_battlers"):
			add_to_group("player_substitutes")
		else:
			add_to_group("enemy_substitutes")

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 16.0
	col.shape = shape
	add_child(col)

	# Pop-in animation
	scale = Vector2(0.2, 0.2)
	if is_inside_tree():
		var tween := create_tween()
		tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		scale = Vector2.ONE
	queue_redraw()


func take_damage(damage: int, _move_data: MoveVFXData = null, _attacker: ArenaBattler = null) -> void:
	if _is_destroyed or damage <= 0:
		return

	hp = maxi(0, hp - damage)
	_hit_flash = 1.0
	hp_changed.emit(hp, max_hp)

	if is_instance_valid(owner_battler):
		var msg := "SUBSTITUTE BROKE!" if hp == 0 else "SUB -%d" % damage
		var col := Color(1.0, 0.55, 0.32) if hp == 0 else Color(0.55, 0.94, 0.68)
		if owner_battler.text_fx and owner_battler.text_fx.has_method("spawn_callout"):
			owner_battler.text_fx.spawn_callout(global_position + Vector2(0, -18), msg, col)
		else:
			owner_battler.show_callout(msg, col)

	if is_inside_tree() and get_tree() != null:
		var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
		if sfx:
			sfx.play(BattleSFX.Cue.PARRY, 0.02, 0.85 if hp == 0 else 1.05)

	if hp <= 0:
		_destroy()
	elif is_inside_tree():
		var shake := create_tween()
		shake.tween_property(self, "_shake_offset", Vector2(4, 0), 0.04)
		shake.tween_property(self, "_shake_offset", Vector2(-4, 0), 0.04)
		shake.tween_property(self, "_shake_offset", Vector2.ZERO, 0.04)


func _destroy() -> void:
	if _is_destroyed:
		return
	_is_destroyed = true
	destroyed.emit()

	if is_inside_tree():
		var pop := create_tween().set_parallel(true)
		pop.tween_property(self, "scale", Vector2(1.4, 0.2), 0.14)
		pop.tween_property(self, "modulate:a", 0.0, 0.14)
		pop.chain().tween_callback(queue_free)
	else:
		queue_free()


func _process(delta: float) -> void:
	if _hit_flash > 0.0 or _shake_offset != Vector2.ZERO:
		_hit_flash = maxf(0.0, _hit_flash - delta * 6.0)
		queue_redraw()


func _draw() -> void:
	var offset := _shake_offset
	var body_col := Color(0.46, 0.82, 0.54).lerp(Color.WHITE, _hit_flash)
	var belly_col := Color(0.86, 0.94, 0.72).lerp(Color.WHITE, _hit_flash)
	var outline_col := Color(0.12, 0.24, 0.16)

	# Ground shadow
	draw_circle(offset + Vector2(0, 12), 12.0, Color(0.0, 0.0, 0.0, 0.30))

	# Decoy doll body + belly
	draw_circle(offset + Vector2(0, 2), 11.0, outline_col)
	draw_circle(offset + Vector2(0, 2), 9.5, body_col)
	draw_circle(offset + Vector2(0, 4), 5.5, belly_col)

	# Head + ears
	draw_circle(offset + Vector2(0, -9), 8.0, outline_col)
	draw_circle(offset + Vector2(0, -9), 6.5, body_col)
	draw_circle(offset + Vector2(-6, -15), 3.0, body_col)
	draw_circle(offset + Vector2(6, -15), 3.0, body_col)

	# Button eyes
	draw_circle(offset + Vector2(-2.5, -10), 1.3, outline_col)
	draw_circle(offset + Vector2(2.5, -10), 1.3, outline_col)

	# Mini HP bar above decoy
	var bar_w := 26.0
	var bar_h := 3.5
	var bar_pos := offset + Vector2(-bar_w * 0.5, -24.0)
	var ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	var fill_col := Color(0.40, 0.94, 0.62) if ratio > 0.5 else Color(0.98, 0.72, 0.28)
	draw_rect(Rect2(bar_pos - Vector2(1, 1), Vector2(bar_w + 2, bar_h + 2)), Color(0.08, 0.10, 0.14, 0.9))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), fill_col)
