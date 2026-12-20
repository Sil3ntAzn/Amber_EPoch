class_name CampCreatureAI
extends Node2D

## Autonomous Party Creature AI for KindleCampfire (res://systems/CampCreatureAI.gd).
## Lives inside ActivePlayArea (y_sort_enabled = true) so creatures depth-sort naturally
## around the firepit, cauldron, and each other with grounded elliptical contact shadows.
##
## Lightweight State Machine:
##   - IDLE_WARM : Resting near the fire with gentle breathing squash-and-stretch bob.
##   - WANDER    : Hopping/walking slowly to a valid clearing point (flipping sprite_h to face movement).
##   - NAP       : Curling up warmly with floating pixel "Zzz" drift glyphs.
##   - REACT_TOY : Dashing toward the physics-arcing Amber Toy, leaping joyfully & bursting hearts.
##   - REACT_PET : Highlighting / subtle zoom pop, joyful hop & floating heart burst.

signal toy_reached(actor: CampCreatureAI)

enum State { IDLE_WARM, WANDER, NAP, REACT_TOY, REACT_PET }

const CLEARING_CENTER := Vector2(192.0, 168.0)
const CLEARING_RX: float = 126.0
const CLEARING_RY: float = 18.0
const FIREPIT_AVOID_RX: float = 44.0
const FIREPIT_AVOID_RY: float = 18.0

var party_index: int = 0
var species_id: String = "kindlony"
var display_name: String = "Kindlony"
var friendship: int = 70
var is_selected: bool = false

var state: State = State.IDLE_WARM
var state_timer: float = 3.0
var wander_target: Vector2 = Vector2.ZERO
var toy_target: Vector2 = Vector2.ZERO
var _toy_arrived_emitted: bool = false

var _sprite: Sprite2D = null
var _shadow_node: _ActorGroundDraw = null
var _zzz_node: _NapZzzDraw = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _t: float = 0.0
var _walk_phase: float = 0.0
var _hop_y: float = 0.0
var _hop_vel: float = 0.0
var _step_bob: float = 0.0
var _pet_zoom_t: float = 0.0
var _base_sprite_scale: Vector2 = Vector2.ONE
var _foot_from_center_y: float = 15.0
var _head_from_foot_y: float = -24.0
var _opaque_half_w: float = 11.5
var _unshaded_mat: CanvasItemMaterial = null


func setup(p_idx: int, mon: Dictionary, start_pos: Vector2, seed_offset: int = 0) -> void:
	party_index = p_idx
	species_id = str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	display_name = str(mon.get("display_name", species_id.capitalize()))
	friendship = int(mon.get("friendship", 70))
	position = start_pos
	_rng.seed = hash("%s_%d_%d" % [species_id, p_idx, seed_offset])
	_t = _rng.randf_range(0.0, TAU)
	state = State.IDLE_WARM
	state_timer = _rng.randf_range(2.2, 4.8)
	_ensure_nodes()
	_apply_species_texture()
	_face_toward(CLEARING_CENTER)


func refresh_from_gamestate() -> void:
	if party_index < 0 or party_index >= GameState.party.size():
		return
	var mon: Dictionary = GameState.party[party_index]
	var new_sp := str(mon.get("species_id", species_id)).strip_edges().to_lower()
	display_name = str(mon.get("display_name", new_sp.capitalize()))
	friendship = int(mon.get("friendship", 70))
	if new_sp != species_id:
		species_id = new_sp
		_apply_species_texture()
	if is_instance_valid(_shadow_node):
		_shadow_node.queue_redraw()


func set_selected(sel: bool) -> void:
	is_selected = sel
	if is_instance_valid(_shadow_node):
		_shadow_node.queue_redraw()


func force_nap() -> void:
	state = State.NAP
	state_timer = _rng.randf_range(4.5, 7.0)
	if is_instance_valid(_zzz_node):
		_zzz_node.visible = true


func react_pet() -> void:
	state = State.REACT_PET
	state_timer = 1.25
	_pet_zoom_t = 1.0
	_hop_vel = -62.0
	if is_instance_valid(_zzz_node):
		_zzz_node.visible = false
	_face_toward(CLEARING_CENTER)


func react_toy(land_pos: Vector2) -> void:
	state = State.REACT_TOY
	toy_target = _clamp_to_clearing(land_pos)
	state_timer = 2.6
	_toy_arrived_emitted = false
	if is_instance_valid(_zzz_node):
		_zzz_node.visible = false
	_face_toward(toy_target)


func celebrate_stew() -> void:
	if state == State.NAP:
		state = State.IDLE_WARM
		state_timer = _rng.randf_range(2.5, 4.2)
		if is_instance_valid(_zzz_node):
			_zzz_node.visible = false
	_hop_vel = -58.0
	_pet_zoom_t = 0.65


func get_heart_spawn_world_pos() -> Vector2:
	# Anchor 12-16px (4.5-5.5px native @3x) above the sprite's exact opaque head top
	var jump_y := minf(0.0, _hop_y + _step_bob)
	return position + Vector2(0.0, _head_from_foot_y + jump_y - 5.0)


func get_jump_height() -> float:
	return maxf(0.0, -(_hop_y + _step_bob))


func get_shadow_scale() -> float:
	var t_jump := clampf(get_jump_height() / 12.0, 0.0, 1.0)
	return lerpf(1.0, 0.75, t_jump)


func _ensure_nodes() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _unshaded_mat == null:
		_unshaded_mat = CanvasItemMaterial.new()
		_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	if not is_instance_valid(_shadow_node):
		_shadow_node = _ActorGroundDraw.new()
		_shadow_node.name = "GroundShadow"
		_shadow_node.actor = self
		_shadow_node.z_index = -1
		add_child(_shadow_node)

	if not is_instance_valid(_sprite):
		_sprite = Sprite2D.new()
		_sprite.name = "CreatureSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.centered = true
		add_child(_sprite)

	if not is_instance_valid(_zzz_node):
		_zzz_node = _NapZzzDraw.new()
		_zzz_node.name = "NapZzz"
		_zzz_node.material = _unshaded_mat
		_zzz_node.position = Vector2(8.0, -28.0)
		_zzz_node.visible = false
		add_child(_zzz_node)


func _apply_species_texture() -> void:
	if not is_instance_valid(_sprite):
		return
	var tex: Texture2D = BW2SpriteAtlas.get_species_texture(species_id)
	if tex == null:
		tex = FusionSpriteBuilder._resolve_base_texture(species_id)
	if tex == null:
		tex = _build_fallback_creature_texture()
	_sprite.texture = tex
	var sz := tex.get_size()
	var max_dim := maxf(1.0, maxf(sz.x, sz.y))
	var target_px := 34.0
	var sc := target_px / max_dim
	_base_sprite_scale = Vector2(sc, sc)
	_sprite.scale = _base_sprite_scale

	# Measure exact opaque foot baseline & head top so shadow, ring, and hearts align per-species
	var foot_from_center := sz.y * 0.44 * sc
	var head_from_foot := -sz.y * 0.78 * sc
	var half_w := sz.x * 0.34 * sc
	var img := tex.get_image()
	if img != null and not img.is_empty():
		var ur := img.get_used_rect()
		if ur.size.x > 0 and ur.size.y > 0:
			foot_from_center = (float(ur.end.y) - sz.y * 0.5) * sc
			head_from_foot = float(ur.position.y - ur.end.y) * sc
			half_w = float(ur.size.x) * 0.5 * sc
	_foot_from_center_y = foot_from_center
	_head_from_foot_y = head_from_foot
	_opaque_half_w = clampf(half_w, 8.5, 14.0)
	_sprite.position = Vector2(0.0, -_foot_from_center_y)
	if is_instance_valid(_zzz_node):
		_zzz_node.position = Vector2(7.0, _head_from_foot_y - 2.0)


static func _build_fallback_creature_texture() -> ImageTexture:
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(4, 21):
		for x in range(5, 19):
			var d := Vector2(float(x) - 11.5, float(y) - 12.5).length()
			if d < 7.5:
				img.set_pixel(x, y, Color("#E47838") if d < 6.0 else Color("#241816"))
	return ImageTexture.create_from_image(img)


func _face_toward(target: Vector2) -> void:
	if not is_instance_valid(_sprite):
		return
	var dx := target.x - position.x
	if absf(dx) > 1.5:
		# Most cutouts face left by default; flip_h when moving/facing right
		_sprite.flip_h = dx > 0.0


func _process(delta: float) -> void:
	_t += delta
	state_timer -= delta

	# Vertical hop physics (snappy grounded bounce)
	if _hop_y < 0.0 or _hop_vel < 0.0:
		_hop_vel += 310.0 * delta
		_hop_y += _hop_vel * delta
		if _hop_y >= 0.0:
			_hop_y = 0.0
			_hop_vel = 0.0

	if _pet_zoom_t > 0.0:
		_pet_zoom_t = maxf(0.0, _pet_zoom_t - delta * 1.6)

	_step_bob = 0.0
	var scale_mod := Vector2.ONE
	var tint := Color.WHITE

	match state:
		State.IDLE_WARM:
			var breath := sin(_t * 3.1) * 0.032
			scale_mod = Vector2(1.0 - breath * 0.6, 1.0 + breath)
			if state_timer <= 0.0:
				if _rng.randf() < 0.62:
					state = State.WANDER
					wander_target = _pick_wander_point()
					state_timer = _rng.randf_range(3.0, 5.5)
					_face_toward(wander_target)
				else:
					state = State.NAP
					state_timer = _rng.randf_range(4.2, 6.8)
					if is_instance_valid(_zzz_node):
						_zzz_node.visible = true

		State.WANDER:
			var to_t := wander_target - position
			var dist := to_t.length()
			if dist <= 3.0 or state_timer <= 0.0:
				state = State.IDLE_WARM
				state_timer = _rng.randf_range(2.6, 5.0)
				_face_toward(CLEARING_CENTER)
			else:
				var spd := 26.0
				var dir := to_t / dist
				position = _clamp_to_clearing(position + dir * spd * delta)
				_face_toward(wander_target)
				var prev_sin := sin(_walk_phase)
				_walk_phase += delta * 11.0
				if prev_sin >= 0.0 and sin(_walk_phase) < 0.0 and AudioManager != null and _rng.randf() < 0.35:
					AudioManager.play_pitched_sfx("ledge_hop", 0.95, 1.05, -18.0, "SFX")
				_step_bob = -absf(sin(_walk_phase)) * 3.0
				scale_mod = Vector2(1.0 + sin(_walk_phase) * 0.03, 1.0 - sin(_walk_phase) * 0.03)

		State.NAP:
			var slow_b := sin(_t * 1.8) * 0.035
			scale_mod = Vector2(1.07 + slow_b, 0.87 - slow_b)
			if is_instance_valid(_zzz_node):
				_zzz_node.visible = true
				_zzz_node.advance(delta)
			if state_timer <= 0.0:
				state = State.IDLE_WARM
				state_timer = _rng.randf_range(2.8, 4.8)
				if is_instance_valid(_zzz_node):
					_zzz_node.visible = false

		State.REACT_TOY:
			var to_toy := toy_target - position
			var dist := to_toy.length()
			if dist > 14.5 and not _toy_arrived_emitted:
				var dash_spd := 76.0
				var dir := to_toy / dist
				position = _clamp_to_clearing(position + dir * dash_spd * delta)
				_face_toward(toy_target)
				_walk_phase += delta * 18.0
				_step_bob = -absf(sin(_walk_phase)) * 4.5
			else:
				if not _toy_arrived_emitted:
					_toy_arrived_emitted = true
					_hop_vel = -74.0
					toy_reached.emit(self)
				var joy := sin(_t * 12.0) * 0.05
				scale_mod = Vector2(1.0 + joy, 1.0 - joy)
			if state_timer <= 0.0:
				state = State.IDLE_WARM
				state_timer = _rng.randf_range(2.6, 4.4)
				_face_toward(CLEARING_CENTER)

		State.REACT_PET:
			var z_boost := sin(_pet_zoom_t * PI) * 0.16
			scale_mod = Vector2(1.0 + z_boost, 1.0 + z_boost)
			tint = Color(1.0 + z_boost * 1.1, 1.0 + z_boost * 0.85, 1.0 + z_boost * 0.35, 1.0)
			if state_timer <= 0.0:
				state = State.IDLE_WARM
				state_timer = _rng.randf_range(2.6, 4.4)

	if is_instance_valid(_sprite) and _sprite.texture != null:
		_sprite.scale = _base_sprite_scale * scale_mod
		# Keep sprite foot baseline pinned tightly to ground y = 0 regardless of breathing/nap scale!
		var scaled_foot_y := _foot_from_center_y * scale_mod.y
		_sprite.position = Vector2(0.0, -scaled_foot_y + _hop_y + _step_bob)
		_sprite.modulate = tint

	if is_instance_valid(_shadow_node):
		_shadow_node.queue_redraw()


func _pick_wander_point() -> Vector2:
	for _i in range(20):
		var ang := _rng.randf_range(0.0, TAU)
		var rad := _rng.randf_range(0.42, 0.94)
		var cand := Vector2(
			CLEARING_CENTER.x + cos(ang) * CLEARING_RX * rad,
			CLEARING_CENTER.y + sin(ang) * CLEARING_RY * rad
		)
		cand = _clamp_to_clearing(cand)
		if cand.distance_to(position) >= 24.0:
			return cand
	return _clamp_to_clearing(position + Vector2(_rng.randf_range(-28.0, 28.0), _rng.randf_range(-10.0, 10.0)))


static func _clamp_to_clearing(p: Vector2) -> Vector2:
	var out := Vector2(clampf(p.x, 66.0, 326.0), clampf(p.y, 126.0, 180.0))
	# Push outside the stone firepit keep-out ellipse
	var rel := Vector2((out.x - CLEARING_CENTER.x) / FIREPIT_AVOID_RX, (out.y - CLEARING_CENTER.y) / FIREPIT_AVOID_RY)
	var d := rel.length()
	if d < 1.0:
		if d < 0.001:
			rel = Vector2(1.0, 0.25).normalized()
		else:
			rel = rel / d
		out = Vector2(
			CLEARING_CENTER.x + rel.x * FIREPIT_AVOID_RX,
			CLEARING_CENTER.y + rel.y * FIREPIT_AVOID_RY
		)
	return out


class _ActorGroundDraw extends Node2D:
	var actor: CampCreatureAI = null

	func _draw() -> void:
		if actor == null:
			return
		# Shadow stays anchored on the ground plane (y = -0.3) and scales 1.0 -> 0.75 with jump height
		var shadow_sc := actor.get_shadow_scale()
		var base_rx := clampf(actor._opaque_half_w * 0.94, 9.5, 13.0)
		var rx := base_rx * shadow_sc
		var ry := 3.4 * shadow_sc
		var shadow_cy := -0.3

		# Grounded elliptical contact shadow right at the sprite's foot baseline
		var pts := PackedVector2Array()
		for i in range(18):
			var a := float(i) * TAU / 18.0
			pts.append(Vector2(cos(a) * rx, shadow_cy + sin(a) * ry))
		draw_colored_polygon(pts, Color(0.02, 0.03, 0.04, 0.56 * shadow_sc))

		# Selected partner warm golden ground halo tightened cleanly to the foot baseline
		if actor.is_selected:
			var ring := PackedVector2Array()
			var pulse := 1.0 + 0.04 * sin(actor._t * 6.0)
			var ring_rx := (base_rx + 2.0) * pulse
			var ring_ry := 4.3 * pulse
			for i in range(25):
				var a := float(i) * TAU / 24.0
				ring.append(Vector2(cos(a) * ring_rx, shadow_cy + sin(a) * ring_ry))
			draw_polyline(ring, Color(1.0, 0.78, 0.30, 0.92), 1.2)

		# Compact mini friendship bar seated snugly flush against the bottom edge of the contact shadow
		var fr_ratio := clampf(float(actor.friendship) / 255.0, 0.0, 1.0)
		var bar_y := 3.8 if actor.is_selected else 2.8
		var bar_r := Rect2(-11.5, bar_y, 23.0, 3.0)
		draw_rect(bar_r, Color(0.06, 0.07, 0.10, 0.90))
		var fill_c := Color("#FFD25A") if actor.friendship >= 200 else Color("#FF74A4")
		draw_rect(Rect2(bar_r.position.x + 1.0, bar_r.position.y + 1.0, (bar_r.size.x - 2.0) * fr_ratio, 1.0), fill_c)
		draw_rect(bar_r, Color(0.78, 0.61, 0.29, 0.70), false, 1.0)


class _NapZzzDraw extends Node2D:
	var _age: float = 0.0

	func advance(delta: float) -> void:
		_age += delta
		queue_redraw()

	func _draw() -> void:
		var fnt := HD2DMenuIcons.get_display_font()
		for i in range(3):
			var p := fmod(_age * 0.52 + float(i) * 0.33, 1.0)
			var pos := Vector2(sin(p * TAU + float(i)) * 3.5 + float(i) * 3.5, -p * 18.0)
			var alpha := sin(p * PI) * 0.96
			var sz := 5 if i == 0 else (6 if i == 1 else 7)
			var ch := "z" if i == 0 else "Z"
			draw_string(fnt, pos + Vector2(1.0, 1.0), ch, HORIZONTAL_ALIGNMENT_LEFT, 12.0, sz, Color(0.04, 0.05, 0.09, alpha))
			draw_string(fnt, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, 12.0, sz, Color(0.86, 0.94, 1.0, alpha))
