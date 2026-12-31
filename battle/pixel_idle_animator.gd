class_name PixelIdleAnimator
extends Node

@export var sprite: Sprite2D
@export var shadow_sprite: Sprite2D
@export var shiny_vfx: ShinySparkleVFX

const IDLE_SHADER := preload("res://shaders/bw2_pixel_idle.gdshader")

var _mat: ShaderMaterial
var _combat_tween: Tween
var _shadow_tween: Tween
var _sheen_tween: Tween
var _base_pos: Vector2
var _base_texture: Texture2D = null
var _is_boss: bool = false
var last_shiny_tier: int = 0 # 0=Normal, 1=Dedicated PNG, 2=Curated Triad, 3=Deterministic Hue Shift


func setup_for_creature(
	types: Array[String],
	is_boss: bool = false,
	force_mode: int = -1,
	is_shiny: bool = false,
	species_id: String = ""
) -> void:
	if not is_instance_valid(sprite):
		return

	cancel_combat_motion()
	if is_instance_valid(_sheen_tween):
		_sheen_tween.kill()
	_is_boss = is_boss
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_base_pos = sprite.position
	_base_texture = sprite.texture

	_mat = ShaderMaterial.new()
	_mat.shader = IDLE_SHADER
	sprite.material = _mat

	var mode := force_mode if force_mode >= 0 else _infer_motion_mode(types)
	var base_speed := 2.2 if is_boss else 2.8
	var base_strength := 1.5 if is_boss else 1.0
	if TrainerSettings != null and not TrainerSettings.battle_animations_enabled:
		base_strength = 0.0

	_mat.set_shader_parameter("motion_mode", mode)
	_mat.set_shader_parameter("speed", base_speed)
	_mat.set_shader_parameter("fps_step", 8.0)
	_mat.set_shader_parameter("strength_px", base_strength)
	_mat.set_shader_parameter("phase_offset", randf() * 6.28)
	_mat.set_shader_parameter("hit_flash", 0.0)
	set_shiny(is_shiny, species_id)

	if _shadow_tween:
		_shadow_tween.kill()
		_shadow_tween = null
	if is_instance_valid(shadow_sprite):
		shadow_sprite.scale = Vector2.ONE
		if mode == 2 and base_strength > 0.0:
			_start_hover_shadow_tween(base_speed)


func set_shiny(enabled: bool, species_id: String = "", custom_hue_shift: float = -1.0) -> void:
	if not is_instance_valid(_mat):
		return
	var sid := species_id.strip_edges().to_lower()
	_mat.set_shader_parameter("shiny_flash", 0.0)
	if not enabled:
		last_shiny_tier = 0
		_mat.set_shader_parameter("is_shiny", false)
		_mat.set_shader_parameter("use_curated_palette", false)
		_mat.set_shader_parameter("sheen_progress", -0.5)
		if is_instance_valid(sprite) and _base_texture != null:
			sprite.texture = _base_texture
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if is_instance_valid(shiny_vfx):
			shiny_vfx.set_ambient_active(false)
		return

	if is_instance_valid(sprite) and _base_texture == null:
		_base_texture = sprite.texture

	# Tier 1: Dedicated shiny sprite asset (res://assets/sprites/battlers/shiny/<species_id>.png or res://assets/sprites/shiny/)
	var dedicated_tex: Texture2D = null
	if custom_hue_shift < 0.0 and not sid.is_empty():
		var tier1_battler_path := "res://assets/sprites/battlers/shiny/%s.png" % sid
		if ResourceLoader.exists(tier1_battler_path):
			dedicated_tex = ResourceLoader.load(tier1_battler_path) as Texture2D
		else:
			dedicated_tex = ShinyVisuals.load_dedicated_shiny_texture(sid)
		if dedicated_tex == null and SpriteRegistry.has_dedicated_shiny_sprite(sid, 0):
			dedicated_tex = SpriteRegistry.get_battle_sprite(sid, 0, true)

	if dedicated_tex != null and is_instance_valid(sprite):
		last_shiny_tier = 1
		sprite.texture = dedicated_tex
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_mat.set_shader_parameter("is_shiny", false)
		_mat.set_shader_parameter("use_curated_palette", false)
	else:
		if is_instance_valid(sprite) and _base_texture != null:
			sprite.texture = _base_texture
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_mat.set_shader_parameter("is_shiny", true)

		# Tier 2: Curated 3-zone palette from res://data/shiny_palettes.json
		var applied_curated := false
		if custom_hue_shift < 0.0 and not sid.is_empty():
			applied_curated = ShinyVisuals.apply_curated_palette_to_material(_mat, sid)
		else:
			_mat.set_shader_parameter("use_curated_palette", false)

		if applied_curated:
			last_shiny_tier = 2
		else:
			# Tier 3: Deterministic hue shift from hash(species_id) strictly clamped to [0.22, 0.78] + 0.15 saturation lift
			last_shiny_tier = 3
			var hue: float = custom_hue_shift
			if hue < 0.0:
				hue = ShinyVisuals.compute_tier3_hue_shift(sid)
			else:
				hue = clampf(fposmod(hue, 1.0), 0.22, 0.78)
			_mat.set_shader_parameter("shiny_hue_shift", hue)
			_mat.set_shader_parameter("shiny_sat_boost", 0.15)
			_mat.set_shader_parameter("shiny_val_boost", 0.06)

	# Trigger entry golden sheen sweep + star ring burst
	if is_inside_tree():
		play_shiny_sheen(0.45)
	if is_instance_valid(shiny_vfx):
		shiny_vfx.play_entry_burst()
		shiny_vfx.set_ambient_active(true)


## Animates the pixel-snapped diagonal golden sheen sweep (-0.2 -> 1.3) on shiny entry/reveal.
func play_shiny_sheen(duration: float = 0.45) -> void:
	if not is_instance_valid(_mat):
		return
	if _sheen_tween:
		_sheen_tween.kill()
	_mat.set_shader_parameter("sheen_progress", -0.2)
	_sheen_tween = create_tween()
	_sheen_tween.tween_method(
		func(val: float) -> void:
			if is_instance_valid(_mat):
				_mat.set_shader_parameter("sheen_progress", val),
		-0.2,
		1.3,
		maxf(0.15, duration)
	)


func _infer_motion_mode(types: Array[String]) -> int:
	for raw_t in types:
		if raw_t.strip_edges().to_lower() == "flying":
			return 1 # Wing-Flap
	for raw_t in types:
		var lt := raw_t.strip_edges().to_lower()
		if lt == "ghost" or lt == "psychic":
			return 2 # Hover
	return 0 # Grounded Breathing


func _start_hover_shadow_tween(speed: float) -> void:
	if _shadow_tween:
		_shadow_tween.kill()
	if not is_instance_valid(shadow_sprite):
		return
	var half_cycle := 1.0 / maxf(0.25, speed)
	_shadow_tween = create_tween().set_loops()
	_shadow_tween.tween_property(shadow_sprite, "scale", Vector2(0.88, 0.88), half_cycle).set_trans(Tween.TRANS_SINE)
	_shadow_tween.tween_property(shadow_sprite, "scale", Vector2(1.0, 1.0), half_cycle).set_trans(Tween.TRANS_SINE)


# Call when Primal Awakening (PRML) or 1-Head Apex Overdrive triggers
func set_overdrive_intensity(active: bool) -> void:
	if not is_instance_valid(_mat):
		return
	_mat.set_shader_parameter("speed", 4.0 if active else (2.2 if _is_boss else 2.6))
	_mat.set_shader_parameter("fps_step", 12.0 if active else 8.0)


func cancel_combat_motion() -> void:
	if is_instance_valid(_combat_tween):
		_combat_tween.kill()
		if is_instance_valid(sprite):
			sprite.position = _base_pos
	_combat_tween = null
	if is_instance_valid(_mat):
		_mat.set_shader_parameter("hit_flash", 0.0)


func _set_combat_offset(offset: Vector2) -> void:
	if is_instance_valid(sprite):
		sprite.position = _base_pos + offset.round()


# Snappy pixel-snapped attack lunge
func play_attack_lunge(direction: Vector2) -> void:
	if not is_instance_valid(sprite):
		return
	cancel_combat_motion()
	if TrainerSettings != null and not TrainerSettings.battle_animations_enabled:
		return
	var dir_n := direction.normalized() if direction.length_squared() > 0.0001 else Vector2.RIGHT
	var lunge_offset := (dir_n * 10.0).round()
	_combat_tween = create_tween()
	_combat_tween.tween_method(_set_combat_offset, Vector2.ZERO, -lunge_offset * 0.28, 0.045)
	_combat_tween.tween_method(_set_combat_offset, -lunge_offset * 0.28, lunge_offset, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_combat_tween.tween_method(_set_combat_offset, lunge_offset, Vector2.ZERO, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


# Crisp 2-frame white hit-flash + horizontal pixel shake
func play_hit_recoil(knockback_dir: float = 1.0) -> void:
	if not is_instance_valid(sprite):
		return
	cancel_combat_motion()
	if TrainerSettings != null and not TrainerSettings.battle_animations_enabled:
		return
	if is_instance_valid(_mat):
		_mat.set_shader_parameter("hit_flash", 1.0)
	_combat_tween = create_tween()
	var shove := Vector2(4.0 * knockback_dir, 0.0)
	_combat_tween.tween_method(_set_combat_offset, Vector2.ZERO, shove, 0.04)
	_combat_tween.tween_method(_set_combat_offset, shove, -shove * 0.5, 0.04)
	_combat_tween.tween_callback(func() -> void:
		if is_instance_valid(_mat):
			_mat.set_shader_parameter("hit_flash", 0.0)
	)
	_combat_tween.tween_method(_set_combat_offset, -shove * 0.5, Vector2.ZERO, 0.06)
