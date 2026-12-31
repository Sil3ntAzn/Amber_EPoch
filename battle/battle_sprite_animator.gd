class_name BattleSpriteAnimator
extends Node2D

## Reusable Gen 5 (Pokémon Black 2 & White 2) Hybrid Battle Sprite Animator
## (res://battle/battle_sprite_animator.gd).
## - Auto-detects multi-frame SpriteFrames (AnimatedSprite2D) vs static 96x96 PNGs (Sprite2D).
## - Anchors pivot cleanly at bottom-center (offset.y = -texture_height / 2) so squash-and-stretch
##   breathing stays planted on the grounded elliptical pixel shadow with zero floating.
## - Preserves FusionSpriteBuilder procedural ShaderMaterials (Badass / Reference / Tri-Core) by
##   routing flash & rim-glow onto a synced silhouette FX overlay whenever an external shader is present.
## - Respects TrainerSettings.get_base_time_scale() & TrainerSettings.screen_shake_enabled and syncs
##   impact freeze frames & trauma cleanly with BattleCameraJuice.

signal animation_started(anim_name: String)
signal animation_finished(anim_name: String)
signal hit_flash_triggered(is_crit: bool, is_super: bool)

enum SpriteMode { STATIC_RIG, MULTI_FRAME }

const FLOATING_TYPES: Array[String] = ["flying", "ghost"]
const FLOATING_ABILITIES: Array[String] = ["levitate", "wind_rider"]
const FLOATING_SPECIES_HINTS: Array[String] = [
	"aerodactyl", "articuno", "zapdos", "moltres", "lugia", "ho_oh", "rayquaza",
	"mew", "mewtwo", "jirachi", "celebi", "gengar", "haunter", "gastly", "dragonite",
	"magnemite", "magneton", "magnezone", "koffing", "weezing", "porygon", "rotom",
	"cryogonal", "hydreigon", "latias", "latios", "giratina", "darkrai", "voltyr",
	"pteravolt", "skyrex", "zephyrax",
]

const INLINE_FX_SHADER_CODE: String = """
shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(0.0, 0.898, 1.0, 1.0);
uniform vec4 status_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float status_mix : hint_range(0.0, 1.0) = 0.0;
uniform float overlay_only : hint_range(0.0, 1.0) = 0.0;
uniform vec2 rim_dir = vec2(-1.0, -1.0);
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	vec2 px = TEXTURE_PIXEL_SIZE;
	float neighbor_a = texture(TEXTURE, UV + rim_dir * px).a;
	float is_edge = 1.0 - step(0.25, neighbor_a);

	if (overlay_only > 0.5) {
		float eff_a = clamp(flash_amount * 0.92 + is_edge * rim_strength * 0.95, 0.0, 1.0) * tex.a;
		vec3 col = mix(rim_color.rgb, flash_color.rgb, clamp(flash_amount, 0.0, 1.0));
		COLOR = vec4(col, eff_a * vertex_tint.a);
	} else {
		vec3 rgb = mix(tex.rgb, tex.rgb * status_tint.rgb, status_mix);
		rgb = mix(rgb, rim_color.rgb, is_edge * rim_strength * 0.92);
		rgb = mix(rgb, flash_color.rgb, flash_amount);
		COLOR = vec4(clamp(rgb, 0.0, 1.0), tex.a) * vertex_tint;
	}
}
"""

static var _shared_fx_shader: Shader = null

@export var base_scale: Vector2 = Vector2.ONE
@export var facing_sign: float = 1.0 # +1.0 for player (facing right), -1.0 for enemy (facing left)
@export var flip_horizontal: bool = false
@export var shadow_base_radius_x: float = 22.0
@export var shadow_base_radius_y: float = 7.0
@export var draw_grounded_shadow: bool = true

var sprite_mode: int = SpriteMode.STATIC_RIG
var is_floating: bool = false
var hp_ratio: float = 1.0
var is_primal_awakened: bool = false
var is_stunned: bool = false
var is_fainted: bool = false
var active_status: String = ""
var current_action: String = "idle"
var camera_juice: BattleCameraJuice = null

var _rig_root: Node2D = null
var _static_sprite: Sprite2D = null
var _anim_sprite: AnimatedSprite2D = null
var _fx_overlay_sprite: Sprite2D = null
var pixel_idle_animator: PixelIdleAnimator = null
var shiny_sparkle_vfx: ShinySparkleVFX = null
var _fx_material: ShaderMaterial = null
var _overlay_material: ShaderMaterial = null
var _uses_external_shader: bool = false
var _base_modulate: Color = Color.WHITE

var _idle_time: float = 0.0
var _hover_height: float = 0.0
var _jump_offset_y: float = 0.0
var _action_offset: Vector2 = Vector2.ZERO
var _recoil_offset: Vector2 = Vector2.ZERO
var _recoil_scale: Vector2 = Vector2.ONE
var _action_scale: Vector2 = Vector2.ONE
var _action_skew_rot: float = 0.0
var _faint_drop_y: float = 0.0
var _faint_alpha: float = 1.0

var _flash_amount: float = 0.0
var _flash_color: Color = Color.WHITE
var _rim_strength: float = 0.0
var _rim_color: Color = Color("#00E5FF")
var _jitter_time: float = 0.0
var _jitter_duration: float = 0.0
var _jitter_amp: float = 0.0

var _action_tween: Tween = null
var _hit_tween: Tween = null
var _afterimage_nodes: Array[Sprite2D] = []
var _ability_fx: Node2D = null
var _ability_glow: float = 0.0
var _ability_color: Color = Color.WHITE
var _ability_tween: Tween = null


static func _get_fx_shader() -> Shader:
	if _shared_fx_shader == null:
		_shared_fx_shader = Shader.new()
		_shared_fx_shader.code = INLINE_FX_SHADER_CODE
	return _shared_fx_shader


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_visual_nodes()
	_sync_pivot_offsets()


func _exit_tree() -> void:
	stop_all_actions()
	_clear_afterimages()


func _ensure_visual_nodes() -> void:
	if is_instance_valid(_rig_root):
		return

	_rig_root = Node2D.new()
	_rig_root.name = "RigRoot"
	_rig_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_rig_root)

	_fx_material = ShaderMaterial.new()
	_fx_material.shader = _get_fx_shader()
	_fx_material.set_shader_parameter("overlay_only", 0.0)

	_overlay_material = ShaderMaterial.new()
	_overlay_material.shader = _get_fx_shader()
	_overlay_material.set_shader_parameter("overlay_only", 1.0)

	_static_sprite = Sprite2D.new()
	_static_sprite.name = "StaticSprite"
	_static_sprite.centered = true
	_static_sprite.flip_h = flip_horizontal
	_static_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_static_sprite.material = _fx_material
	_rig_root.add_child(_static_sprite)

	_anim_sprite = AnimatedSprite2D.new()
	_anim_sprite.name = "AnimatedSprite"
	_anim_sprite.centered = true
	_anim_sprite.flip_h = flip_horizontal
	_anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim_sprite.material = _fx_material
	_anim_sprite.visible = false
	_rig_root.add_child(_anim_sprite)

	_fx_overlay_sprite = Sprite2D.new()
	_fx_overlay_sprite.name = "ShaderFXOverlay"
	_fx_overlay_sprite.centered = true
	_fx_overlay_sprite.flip_h = flip_horizontal
	_fx_overlay_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx_overlay_sprite.material = _overlay_material
	_fx_overlay_sprite.z_index = 2
	_fx_overlay_sprite.visible = false
	_rig_root.add_child(_fx_overlay_sprite)

	shiny_sparkle_vfx = ShinySparkleVFX.new()
	shiny_sparkle_vfx.name = "ShinySparkleVFX"
	shiny_sparkle_vfx.z_index = 4
	_rig_root.add_child(shiny_sparkle_vfx)

	pixel_idle_animator = PixelIdleAnimator.new()
	pixel_idle_animator.name = "PixelIdleAnimator"
	pixel_idle_animator.sprite = _static_sprite
	pixel_idle_animator.shiny_vfx = shiny_sparkle_vfx
	add_child(pixel_idle_animator)


func get_sprite_2d() -> Sprite2D:
	_ensure_visual_nodes()
	return _static_sprite


func get_animated_sprite_2d() -> AnimatedSprite2D:
	_ensure_visual_nodes()
	return _anim_sprite


func get_rig_root() -> Node2D:
	_ensure_visual_nodes()
	return _rig_root


func get_sprite_offset() -> Vector2:
	_ensure_visual_nodes()
	if sprite_mode == SpriteMode.MULTI_FRAME and is_instance_valid(_anim_sprite):
		return _anim_sprite.offset
	return _static_sprite.offset if is_instance_valid(_static_sprite) else Vector2.ZERO


func get_current_shadow_scale() -> float:
	var lift: float = maxf(0.0, _hover_height - _jump_offset_y)
	var faint_mult: float = clampf(_faint_alpha, 0.15, 1.0)
	return clampf((1.0 - lift / 44.0) * faint_mult, 0.45, 1.15)


func bind_camera_juice(juice: BattleCameraJuice) -> void:
	camera_juice = juice


func set_flip_h(flipped: bool) -> void:
	flip_horizontal = flipped
	facing_sign = -1.0 if flipped else 1.0
	_ensure_visual_nodes()
	_static_sprite.flip_h = flipped
	_anim_sprite.flip_h = flipped
	_fx_overlay_sprite.flip_h = flipped


func set_hp_ratio(ratio: float) -> void:
	hp_ratio = clampf(ratio, 0.0, 1.0)


func set_floating(floating: bool) -> void:
	is_floating = floating
	if not is_floating:
		_hover_height = 0.0


func detect_floating_from_metadata(species_id: String, types: Array = [], ability_id: String = "") -> bool:
	var sp := species_id.strip_edges().to_lower()
	var ab := ability_id.strip_edges().to_lower()
	if FLOATING_ABILITIES.has(ab):
		set_floating(true)
		return true
	for raw_t in types:
		if FLOATING_TYPES.has(str(raw_t).strip_edges().to_lower()):
			set_floating(true)
			return true
	for hint in FLOATING_SPECIES_HINTS:
		if sp == hint or sp.contains(hint):
			set_floating(true)
			return true
	set_floating(false)
	return false


func set_primal_awakened(awakened: bool) -> void:
	is_primal_awakened = awakened
	if is_instance_valid(pixel_idle_animator):
		pixel_idle_animator.set_overdrive_intensity(awakened)


func set_overdrive_intensity(active: bool) -> void:
	if is_instance_valid(pixel_idle_animator):
		pixel_idle_animator.set_overdrive_intensity(active)


func set_stunned(stunned: bool) -> void:
	is_stunned = stunned


func set_status(status_name: String) -> void:
	active_status = status_name.strip_edges().to_lower()


func set_sprite_frames(frames: SpriteFrames, is_shiny: bool = false) -> void:
	_ensure_visual_nodes()
	if frames == null:
		return
	sprite_mode = SpriteMode.MULTI_FRAME
	_uses_external_shader = false
	_static_sprite.visible = false
	_fx_overlay_sprite.visible = false
	_anim_sprite.visible = true
	_anim_sprite.sprite_frames = frames
	_anim_sprite.material = _fx_material
	_base_modulate = Color(1.16, 1.08, 0.72, 1.0) if is_shiny else Color.WHITE
	_anim_sprite.modulate = _base_modulate
	_play_multiframe_anim("idle")
	_sync_pivot_offsets()


func set_static_texture(tex: Texture2D, external_material: Material = null, is_shiny: bool = false) -> void:
	_ensure_visual_nodes()
	sprite_mode = SpriteMode.STATIC_RIG
	_anim_sprite.visible = false
	_static_sprite.visible = true
	_static_sprite.texture = tex
	_fx_overlay_sprite.texture = tex

	if external_material != null and external_material != _fx_material:
		_uses_external_shader = true
		_static_sprite.material = external_material
		_base_modulate = Color.WHITE
	else:
		_uses_external_shader = false
		_static_sprite.material = _fx_material
		_base_modulate = Color(1.16, 1.08, 0.72, 1.0) if is_shiny else Color.WHITE

	_static_sprite.modulate = _base_modulate
	_sync_pivot_offsets()


func apply_creature_visual(creature_dict: Dictionary) -> Dictionary:
	_ensure_visual_nodes()
	var is_shiny: bool = bool(creature_dict.get("is_shiny", creature_dict.get("shiny", false)))
	var sp_id: String = str(creature_dict.get("species_id", "kindlony")).strip_edges().to_lower()
	var raw_types: Variant = creature_dict.get("types", [])
	var types_arr: Array = (raw_types as Array) if raw_types is Array else []
	detect_floating_from_metadata(sp_id, types_arr, str(creature_dict.get("ability", "")))

	# Auto-detect multi-frame SpriteFrames if supplied by PMDSpriteController / creature payload
	var maybe_frames: Variant = creature_dict.get("sprite_frames", null)
	if maybe_frames is SpriteFrames:
		set_sprite_frames(maybe_frames as SpriteFrames, is_shiny)
		return { "mode": "multi_frame", "sprite_frames": maybe_frames }

	# Standard FusionSpriteBuilder visual resolution (static 96x96 PNG or procedural fusion shader)
	_static_sprite.material = null
	var vis: Dictionary = FusionSpriteBuilder.apply_creature_visual(_static_sprite, creature_dict)
	var assigned_mat: Material = _static_sprite.material
	var tex: Texture2D = _static_sprite.texture
	set_static_texture(tex, assigned_mat, is_shiny)
	if is_instance_valid(pixel_idle_animator) and assigned_mat == null:
		var typed_arr: Array[String] = []
		for rt in types_arr:
			typed_arr.append(str(rt))
		var is_boss_mon := bool(creature_dict.get("is_triple_fused", false)) or bool(creature_dict.get("is_alpha", false))
		var inferred_mode := SpriteIdleAnimator.classify_motion_mode(creature_dict)
		var fid_vis := str(creature_dict.get("current_form_id", "")).strip_edges().to_lower()
		var sr_sp_key := fid_vis if (not fid_vis.is_empty() and (LegendaryFormManager.has_form(fid_vis) or DeoxysFormDB.FORM_ORDER.has(fid_vis))) else SpriteRegistry.resolve_creature_key(creature_dict)
		pixel_idle_animator.setup_for_creature(typed_arr, is_boss_mon, inferred_mode, is_shiny, sr_sp_key if not sr_sp_key.is_empty() else sp_id)
		_uses_external_shader = true
		if is_primal_awakened:
			pixel_idle_animator.set_overdrive_intensity(true)
	reset_pose(false)
	return vis


func _sync_pivot_offsets() -> void:
	if not is_instance_valid(_static_sprite):
		return
	var tex_h: float = 64.0
	if sprite_mode == SpriteMode.MULTI_FRAME and is_instance_valid(_anim_sprite) and _anim_sprite.sprite_frames != null:
		var anim_name: StringName = _anim_sprite.animation
		if not _anim_sprite.sprite_frames.has_animation(anim_name):
			var names := _anim_sprite.sprite_frames.get_animation_names()
			if not names.is_empty():
				anim_name = names[0]
		if _anim_sprite.sprite_frames.has_animation(anim_name) and _anim_sprite.sprite_frames.get_frame_count(anim_name) > 0:
			var frame_tex: Texture2D = _anim_sprite.sprite_frames.get_frame_texture(anim_name, 0)
			if frame_tex != null:
				tex_h = float(frame_tex.get_height())
		_anim_sprite.offset = Vector2(0.0, -tex_h * 0.5)
	else:
		if _static_sprite.texture != null:
			tex_h = float(_static_sprite.texture.get_height())
		_static_sprite.offset = Vector2(0.0, -tex_h * 0.5)
		if is_instance_valid(_fx_overlay_sprite):
			_fx_overlay_sprite.offset = _static_sprite.offset
	if is_instance_valid(shiny_sparkle_vfx):
		shiny_sparkle_vfx.position = Vector2(0.0, -tex_h * 0.5)


func _cancel_action_pose() -> void:
	if is_instance_valid(_action_tween):
		_action_tween.kill()
		_action_tween = null
	_action_offset = Vector2.ZERO
	_action_scale = Vector2.ONE
	_action_skew_rot = 0.0
	_jump_offset_y = 0.0
	_rim_strength = 0.0


func stop_all_actions() -> void:
	_cancel_action_pose()
	_clear_ability_proc()
	_clear_afterimages()
	if is_instance_valid(pixel_idle_animator):
		pixel_idle_animator.cancel_combat_motion()
	_recoil_scale = Vector2.ONE
	_recoil_offset = Vector2.ZERO
	_jitter_time = 0.0
	_flash_amount = 0.0
	if is_instance_valid(_hit_tween):
		_hit_tween.kill()
		_hit_tween = null


func reset_pose(clear_faint: bool = true) -> void:
	stop_all_actions()
	_clear_afterimages()
	_action_offset = Vector2.ZERO
	_recoil_offset = Vector2.ZERO
	_action_scale = Vector2.ONE
	_action_skew_rot = 0.0
	_jump_offset_y = 0.0
	_flash_amount = 0.0
	_rim_strength = 0.0
	_jitter_time = 0.0
	_jitter_amp = 0.0
	current_action = "idle"
	if clear_faint:
		is_fainted = false
		_faint_drop_y = 0.0
		_faint_alpha = 1.0
		visible = true
	if sprite_mode == SpriteMode.MULTI_FRAME:
		_play_multiframe_anim("idle")
	_apply_shader_uniforms()
	queue_redraw()


# ==============================================================================
# Core BW2 Combat Animations
# ==============================================================================

func play_physical_attack(target_world_pos: Vector2, hit_stop_sec: float = 0.05) -> void:
	_ensure_visual_nodes()
	if is_fainted or not _animations_enabled():
		return
	_cancel_action_pose()

	current_action = "physical_attack"
	animation_started.emit("physical_attack")
	if sprite_mode == SpriteMode.MULTI_FRAME:
		_play_multiframe_anim("attack")

	var delta_vec: Vector2 = target_world_pos - global_position
	var lunge_vec: Vector2 = delta_vec * 0.56
	if lunge_vec.length_squared() < 16.0:
		lunge_vec = Vector2(facing_sign * 42.0, -6.0)
	var lunge_dir: Vector2 = lunge_vec.normalized()
	var pullback: Vector2 = -lunge_dir * 10.0

	_action_tween = create_tween()

	# 1. Anticipation squash & pull-back (0.07s, snappy TRANS_CUBIC)
	_action_tween.set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", pullback, 0.07).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_scale", Vector2(1.16, 0.85), 0.07).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_skew_rot", -0.10 * facing_sign, 0.07)

	# 2. High-speed dash lunge toward target (0.09s) with 3 ghost afterimages
	_action_tween.chain().tween_callback(func() -> void: _spawn_afterimage(0.50))
	_action_tween.set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", lunge_vec, 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_scale", Vector2(1.24, 0.82), 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_jump_offset_y", -9.0, 0.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_skew_rot", 0.14 * facing_sign, 0.09)
	_action_tween.tween_callback(func() -> void: _spawn_afterimage(0.38)).set_delay(0.03)
	_action_tween.tween_callback(func() -> void: _spawn_afterimage(0.28)).set_delay(0.065)

	# 3. Impact freeze pause synced with BattleCameraJuice hit-stop
	_action_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(camera_juice) and hit_stop_sec > 0.0:
			camera_juice.trigger_hit_stop(hit_stop_sec)
	)
	_action_tween.tween_interval(maxf(0.03, hit_stop_sec))

	# 4. Snappy spring-back to home position (0.16s)
	_action_tween.chain().set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", Vector2.ZERO, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_jump_offset_y", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_action_tween.tween_property(self, "_action_skew_rot", 0.0, 0.16)

	_action_tween.chain().tween_callback(func() -> void:
		current_action = "idle"
		if sprite_mode == SpriteMode.MULTI_FRAME:
			_play_multiframe_anim("idle")
		animation_finished.emit("physical_attack")
	)


func play_special_attack(rim_color: Color = Color("#00E5FF")) -> void:
	_ensure_visual_nodes()
	if is_fainted or not _animations_enabled():
		return
	_cancel_action_pose()

	current_action = "special_attack"
	animation_started.emit("special_attack")
	if sprite_mode == SpriteMode.MULTI_FRAME:
		_play_multiframe_anim("attack")

	_rim_color = rim_color
	var kickback := Vector2(-facing_sign * 10.0, 0.0)

	_action_tween = create_tween()

	# 1. Upward charge stretch + glowing cyan/amber rim-glow (0.11s)
	_action_tween.set_parallel(true)
	_action_tween.tween_property(self, "_action_scale", Vector2(0.88, 1.16), 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_jump_offset_y", -5.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_rim_strength", 1.0, 0.11).set_trans(Tween.TRANS_CUBIC)

	# 2. Sharp horizontal recoil kickback as beam/projectile fires (0.08s)
	_action_tween.chain().set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", kickback, 0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_scale", Vector2(1.14, 0.88), 0.08).set_trans(Tween.TRANS_CUBIC)
	_action_tween.tween_property(self, "_action_skew_rot", -0.10 * facing_sign, 0.08)

	# 3. Settle cleanly back into idle (0.15s)
	_action_tween.chain().set_parallel(true)
	_action_tween.tween_property(self, "_action_offset", Vector2.ZERO, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_action_scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_jump_offset_y", 0.0, 0.15)
	_action_tween.tween_property(self, "_action_skew_rot", 0.0, 0.15)
	_action_tween.tween_property(self, "_rim_strength", 0.0, 0.16)

	_action_tween.chain().tween_callback(func() -> void:
		current_action = "idle"
		if sprite_mode == SpriteMode.MULTI_FRAME:
			_play_multiframe_anim("idle")
		animation_finished.emit("special_attack")
	)


func play_hit_reaction(is_crit: bool = false, is_super: bool = false) -> void:
	_ensure_visual_nodes()
	if is_instance_valid(_hit_tween):
		_hit_tween.kill()

	if not _animations_enabled():
		_recoil_scale = Vector2.ONE
		_recoil_offset = Vector2.ZERO
		_flash_amount = 0.0
		return
	animation_started.emit("hit_reaction")
	hit_flash_triggered.emit(is_crit, is_super)
	if is_fainted:
		# Already mid-faint drop: only pulse white flash briefly without resetting faint scale/drop
		_flash_amount = 0.85
		_flash_color = Color.WHITE
		_hit_tween = create_tween()
		_hit_tween.tween_property(self, "_flash_amount", 0.0, 0.14)
		return
	if sprite_mode == SpriteMode.MULTI_FRAME:
		_play_multiframe_anim("hurt")

	var heavy: bool = is_crit or is_super
	_flash_amount = 1.0
	if is_crit:
		_flash_color = Color(1.0, 0.92, 0.58, 1.0)
	elif is_super:
		_flash_color = Color(1.0, 0.80, 0.45, 1.0)
	else:
		_flash_color = Color.WHITE

	var shake_ok: bool = TrainerSettings == null or TrainerSettings.screen_shake_enabled
	var kb_dist: float = 12.0 if heavy else 7.0
	var kb_vec: Vector2 = Vector2(-facing_sign * kb_dist, 0.0)
	var flash_dur: float = 0.24 if heavy else 0.16

	if shake_ok:
		_jitter_amp = 5.0 if heavy else 3.0
		_jitter_duration = 0.22 if heavy else 0.14
		_jitter_time = _jitter_duration
	else:
		_jitter_amp = 0.0
		_jitter_time = 0.0

	if is_instance_valid(camera_juice):
		if heavy:
			camera_juice.trigger_hit_stop(0.065 if is_crit else 0.05)
			camera_juice.add_shake(5.2 if is_crit else 3.8, 0.22)
		else:
			camera_juice.add_shake(2.4, 0.12)

	_hit_tween = create_tween()
	_hit_tween.set_parallel(true)
	_hit_tween.tween_property(self, "_recoil_offset", kb_vec, 0.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hit_tween.tween_property(self, "_recoil_scale", Vector2(1.20 if heavy else 1.13, 0.80 if heavy else 0.87), 0.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hit_tween.tween_property(self, "_flash_amount", 0.0, flash_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_hit_tween.chain().set_parallel(true)
	_hit_tween.tween_property(self, "_recoil_offset", Vector2.ZERO, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hit_tween.tween_property(self, "_recoil_scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_hit_tween.chain().tween_callback(func() -> void:
		if sprite_mode == SpriteMode.MULTI_FRAME and not is_fainted:
			_play_multiframe_anim("idle")
		animation_finished.emit("hit_reaction")
	)


func play_faint() -> void:
	_ensure_visual_nodes()
	stop_all_actions()
	is_fainted = true
	current_action = "faint"
	animation_started.emit("faint")
	if not _animations_enabled():
		_faint_alpha = 0.0
		animation_finished.emit("faint")
		return

	_action_tween = create_tween().set_parallel(true)
	_action_tween.tween_property(self, "_faint_drop_y", 26.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_action_tween.tween_property(self, "_faint_alpha", 0.0, 0.24).set_trans(Tween.TRANS_SINE)
	_action_tween.tween_property(self, "_action_scale", Vector2(1.12, 0.65), 0.24)
	_action_tween.chain().tween_callback(func() -> void:
		animation_finished.emit("faint")
	)


func play_switch_in(accent: Color = Color("#00E5FF")) -> void:
	_ensure_visual_nodes()
	reset_pose(true)
	if not _animations_enabled():
		return
	current_action = "switch_in"
	animation_started.emit("switch_in")
	_flash_amount = 0.85
	_flash_color = accent.lightened(0.45)
	_action_scale = Vector2(0.35, 1.35)
	_jump_offset_y = -12.0

	_action_tween = create_tween().set_parallel(true)
	_action_tween.tween_property(self, "_action_scale", Vector2(1.10, 0.90), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "_jump_offset_y", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_hit_tween = create_tween()
	_hit_tween.tween_property(self, "_flash_amount", 0.0, 0.20)
	_action_tween.chain().tween_property(self, "_action_scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_SINE)
	_action_tween.chain().tween_callback(func() -> void:
		current_action = "idle"
		animation_finished.emit("switch_in")
	)


# ==============================================================================
# Continuous BW2 Idle Loop, Grounded Shadow & Ghost Afterimages
# ==============================================================================

func _process(delta: float) -> void:
	if not is_instance_valid(_rig_root):
		return

	# Slower, heavier breathing cadence below 25% HP (authentic Gen 5 critical-HP feel)
	var cadence: float = 0.56 if hp_ratio < 0.25 else (0.82 if hp_ratio < 0.50 else 1.0)
	if is_stunned:
		cadence = 0.45
	_idle_time += delta * cadence

	# 1. Idle Breathing / Floating Hover Calculation
	var idle_scale_x: float = 1.0
	var idle_scale_y: float = 1.0
	var idle_rot: float = 0.0
	if is_floating:
		_hover_height = 6.5 + sin(_idle_time * 3.4) * 3.8
		var flt_breath: float = sin(_idle_time * 2.8) * 0.024
		idle_scale_y = 1.0 + flt_breath
		idle_scale_x = 1.0 - flt_breath * 0.75
		idle_rot = sin(_idle_time * 1.9) * 0.026
	else:
		_hover_height = 0.0
		# Grounded species: scale.y oscillates 0.96 -> 1.04, scale.x inverse 1.03 -> 0.97
		var breath_wave: float = sin(_idle_time * 3.6)
		idle_scale_y = 1.0 + breath_wave * 0.04
		idle_scale_x = 1.0 - breath_wave * 0.03
		if hp_ratio < 0.25:
			idle_scale_y *= 0.95
			idle_scale_x *= 1.03
		idle_rot = sin(_idle_time * 1.8) * 0.015

	# 2. Damped Horizontal Hit Jitter (gated cleanly by screen_shake_enabled)
	var jitter_vec := Vector2.ZERO
	if _jitter_time > 0.0:
		if TrainerSettings != null and not TrainerSettings.screen_shake_enabled:
			_jitter_time = 0.0
		else:
			_jitter_time = maxf(0.0, _jitter_time - delta)
			var j_ratio: float = _jitter_time / maxf(0.01, _jitter_duration)
			var j_mag: float = _jitter_amp * j_ratio
			jitter_vec = Vector2(sin(_jitter_time * 95.0) * j_mag, 0.0)

	# 3. Apply Composite Bottom-Center Transform
	var total_pos := _action_offset + _recoil_offset + jitter_vec
	total_pos.y += -_hover_height + _jump_offset_y + _faint_drop_y
	var animate := _animations_enabled()
	_rig_root.position = total_pos.round() if animate else Vector2.ZERO
	_rig_root.scale = base_scale * (Vector2(idle_scale_x, idle_scale_y) * _action_scale * _recoil_scale if animate else Vector2.ONE)
	_rig_root.rotation = idle_rot + _action_skew_rot if animate else 0.0

	# 4. Modulate & Inline Shader Sync (Primal / Stunned / Faint / Status / Flash / Rim)
	var mod_col := _base_modulate
	if is_primal_awakened:
		var pulse := 0.5 + 0.5 * sin(_idle_time * 8.0)
		mod_col = Color(1.18 + pulse * 0.16, 1.06 + pulse * 0.10, 0.84 + pulse * 0.28, 1.0)
	elif is_stunned:
		var daze := 0.55 + 0.45 * sin(_idle_time * 12.0)
		mod_col = Color(0.75 + 0.25 * daze, 0.92, 1.15, 0.92)
	mod_col.a *= _faint_alpha

	if sprite_mode == SpriteMode.MULTI_FRAME and is_instance_valid(_anim_sprite):
		_anim_sprite.modulate = mod_col
	elif is_instance_valid(_static_sprite):
		_static_sprite.modulate = mod_col

	_apply_shader_uniforms()
	queue_redraw()


func is_dizzy_orbit_active() -> bool:
	return is_stunned and _faint_alpha > 0.05


func _animations_enabled() -> bool:
	return TrainerSettings == null or TrainerSettings.battle_animations_enabled


func _clear_ability_proc() -> void:
	if is_instance_valid(_ability_tween):
		_ability_tween.kill()
	_ability_glow = 0.0
	if is_instance_valid(_ability_fx):
		_ability_fx.hide()
		_ability_fx.queue_free()
	_ability_fx = null


func play_ability_proc(ability_id: String, accent: Color) -> bool:
	if not is_inside_tree() or is_fainted or not _animations_enabled():
		return false
	_ensure_visual_nodes()
	_clear_ability_proc()
	_ability_color = accent
	_ability_glow = 0.95
	_ability_fx = Node2D.new()
	_ability_fx.name = "AbilityProc"
	_ability_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_ability_fx)
	var style := PixelBattleVFX.get_ability_proc_style(ability_id)
	var tex: Texture2D
	match style:
		"field", "debuff":
			tex = PixelBattleVFX.get_spread_ring_texture(accent)
		"brace", "absorb":
			tex = PixelBattleVFX.get_guard_hex_texture(facing_sign > 0.0)
		"restore":
			tex = PixelBattleVFX.get_status_particle_texture("heal_plus", accent)
		_:
			tex = PixelBattleVFX.get_status_particle_texture("buff_up", accent)
	var pulse := Sprite2D.new()
	pulse.texture = tex
	pulse.position.y = -15.0
	pulse.scale = Vector2(0.7, 0.46)
	pulse.modulate = accent.lightened(0.28)
	_ability_fx.add_child(pulse)
	_ability_tween = create_tween().set_parallel(true)
	_ability_tween.tween_property(self, "_ability_glow", 0.0, 0.32)
	_ability_tween.tween_property(pulse, "scale", Vector2(1.16, 0.88), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_ability_tween.tween_property(_ability_fx, "modulate:a", 0.0, 0.32)
	var mote_kind := "spark"
	if style == "boost":
		mote_kind = "buff_up"
	elif style == "restore":
		mote_kind = "heal_plus"
	var mote_tex := PixelBattleVFX.get_status_particle_texture(mote_kind, accent)
	for i in range(6):
		var dir := Vector2.from_angle(TAU * float(i) / 6.0)
		var mote := Sprite2D.new()
		mote.texture = mote_tex
		mote.scale = Vector2(0.5, 0.5)
		var center := Vector2(0, -26)
		mote.position = (center + dir * (24.0 if style == "absorb" else 8.0)).round()
		var end := center if style == "absorb" else center + dir * 23.0 + Vector2(0, -8)
		_ability_fx.add_child(mote)
		_ability_tween.tween_property(mote, "position", end.round(), 0.28)
	var effect := _ability_fx
	_ability_tween.chain().tween_callback(effect.queue_free)
	return true


func get_effective_rim_strength() -> float:
	if is_primal_awakened and _faint_alpha > 0.05:
		var pulse_rim: float = 0.58 + 0.28 * sin(_idle_time * 6.5)
		return maxf(maxf(_rim_strength, _ability_glow), pulse_rim)
	return maxf(_rim_strength, _ability_glow)


func _apply_shader_uniforms() -> void:
	var st_tint: Color = Color.WHITE
	var st_mix: float = 0.0
	match active_status:
		"burn":
			st_tint = Color(1.0, 0.68, 0.52)
			st_mix = 0.32
		"poison", "badly_poisoned":
			st_tint = Color(0.84, 0.62, 1.0)
			st_mix = 0.34
		"paralysis":
			st_tint = Color(1.0, 0.94, 0.48)
			st_mix = 0.28
		"freeze":
			st_tint = Color(0.65, 0.92, 1.0)
			st_mix = 0.40
		"sleep":
			st_tint = Color(0.78, 0.84, 0.98)
			st_mix = 0.24

	var eff_rim_strength: float = get_effective_rim_strength()
	var rim_dir := Vector2(1.0 if flip_horizontal else -1.0, -1.0)
	var eff_rim_color := _rim_color if _rim_strength > 0.05 else Color("#FFB020")
	if _ability_glow > _rim_strength:
		eff_rim_color = _ability_color
	var idle_mat := _static_sprite.material as ShaderMaterial
	if _uses_external_shader and idle_mat != null and idle_mat.shader == PixelIdleAnimator.IDLE_SHADER:
		_fx_overlay_sprite.visible = false
		idle_mat.set_shader_parameter("combat_flash_amount", _flash_amount)
		idle_mat.set_shader_parameter("combat_flash_color", _flash_color)
		idle_mat.set_shader_parameter("rim_strength", eff_rim_strength)
		idle_mat.set_shader_parameter("rim_color", eff_rim_color)
		idle_mat.set_shader_parameter("rim_dir", rim_dir)
		return

	if _uses_external_shader:
		if is_instance_valid(_fx_overlay_sprite) and _overlay_material != null:
			var show_fx: bool = (_flash_amount > 0.01 or eff_rim_strength > 0.01) and _faint_alpha > 0.05
			_fx_overlay_sprite.visible = show_fx
			_fx_overlay_sprite.modulate.a = _faint_alpha
			if show_fx:
				_overlay_material.set_shader_parameter("flash_amount", _flash_amount)
				_overlay_material.set_shader_parameter("flash_color", _flash_color)
				_overlay_material.set_shader_parameter("rim_strength", eff_rim_strength)
				_overlay_material.set_shader_parameter("rim_color", eff_rim_color)
				_overlay_material.set_shader_parameter("rim_dir", rim_dir)
	elif _fx_material != null:
		if is_instance_valid(_fx_overlay_sprite):
			_fx_overlay_sprite.visible = false
		_fx_material.set_shader_parameter("flash_amount", _flash_amount)
		_fx_material.set_shader_parameter("flash_color", _flash_color)
		_fx_material.set_shader_parameter("rim_strength", eff_rim_strength)
		_fx_material.set_shader_parameter("rim_color", eff_rim_color)
		_fx_material.set_shader_parameter("rim_dir", rim_dir)
		_fx_material.set_shader_parameter("status_tint", st_tint)
		_fx_material.set_shader_parameter("status_mix", st_mix)


func _spawn_afterimage(start_alpha: float = 0.42) -> void:
	if not is_inside_tree() or not _animations_enabled():
		return
	var tex: Texture2D = null
	var off: Vector2 = Vector2.ZERO
	if sprite_mode == SpriteMode.MULTI_FRAME and is_instance_valid(_anim_sprite) and _anim_sprite.sprite_frames != null:
		var anim_n := _anim_sprite.animation
		if _anim_sprite.sprite_frames.has_animation(anim_n):
			tex = _anim_sprite.sprite_frames.get_frame_texture(anim_n, _anim_sprite.frame)
		off = _anim_sprite.offset
	elif is_instance_valid(_static_sprite):
		tex = _static_sprite.texture
		off = _static_sprite.offset
	if tex == null:
		return

	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.centered = true
	ghost.offset = off
	ghost.flip_h = flip_horizontal
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.position = _rig_root.position
	ghost.scale = _rig_root.scale
	ghost.rotation = _rig_root.rotation
	ghost.z_index = -1
	var tint := Color("#00E5FF") if facing_sign > 0.0 else Color("#FFB020")
	ghost.modulate = Color(tint.r, tint.g, tint.b, start_alpha)
	add_child(ghost)
	_afterimage_nodes.append(ghost)

	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_afterimage_nodes.erase(ghost)
		if is_instance_valid(ghost):
			ghost.queue_free()
	)


func _clear_afterimages() -> void:
	for g in _afterimage_nodes:
		if is_instance_valid(g):
			g.queue_free()
	_afterimage_nodes.clear()


func _play_multiframe_anim(anim_name: String) -> void:
	if not is_instance_valid(_anim_sprite) or _anim_sprite.sprite_frames == null:
		return
	if _anim_sprite.sprite_frames.has_animation(anim_name):
		_anim_sprite.play(anim_name)
	elif _anim_sprite.sprite_frames.has_animation("idle"):
		_anim_sprite.play("idle")


func _draw() -> void:
	if not draw_grounded_shadow or _faint_alpha <= 0.05:
		return

	# Crisp pixel-aligned elliptical obsidian shadow anchored directly under the feet (local Vector2.ZERO)
	var sc := get_current_shadow_scale()
	var rx := shadow_base_radius_x * sc
	var ry := shadow_base_radius_y * sc
	var sx := _action_offset.x + _recoil_offset.x
	var sy := _action_offset.y + _recoil_offset.y

	var outer_pts := PackedVector2Array()
	var inner_pts := PackedVector2Array()
	const SEGS := 20
	for i in range(SEGS):
		var ang := (float(i) / float(SEGS)) * TAU
		var c := cos(ang)
		var s := sin(ang)
		outer_pts.append(Vector2(sx + c * rx, sy + s * ry))
		inner_pts.append(Vector2(sx + c * rx * 0.68, sy + s * ry * 0.65))

	draw_colored_polygon(outer_pts, Color(0.03, 0.04, 0.08, 0.42 * _faint_alpha))
	draw_colored_polygon(inner_pts, Color(0.02, 0.03, 0.06, 0.68 * _faint_alpha))
	if is_primal_awakened:
		var aura_pts := outer_pts.duplicate()
		aura_pts.append(outer_pts[0])
		draw_polyline(aura_pts, Color(1.0, 0.72, 0.18, 0.75 * _faint_alpha), 1.5)

	# Dizzy Stun-to-Catch orbiting star ring above the creature's crown
	if is_dizzy_orbit_active():
		var crown_h: float = absf(get_sprite_offset().y) * 1.9 * base_scale.y
		var orbit_center := Vector2(sx, sy - _hover_height + _jump_offset_y - maxf(34.0, crown_h) - 6.0)
		var orb_rx: float = 17.0
		var orb_ry: float = 5.0
		var ring_pts := PackedVector2Array()
		for ri in range(18):
			var ra := (float(ri) / 18.0) * TAU
			ring_pts.append(orbit_center + Vector2(cos(ra) * orb_rx, sin(ra) * orb_ry))
		ring_pts.append(ring_pts[0])
		draw_polyline(ring_pts, Color(0.0, 0.898, 1.0, 0.42 * _faint_alpha), 1.0)
		for si in range(3):
			var ang := _idle_time * 5.2 + float(si) * (TAU / 3.0)
			var star_pos := orbit_center + Vector2(cos(ang) * orb_rx, sin(ang) * orb_ry)
			var star_col := Color("#FFB020") if si % 2 == 0 else Color("#00E5FF")
			star_col.a = _faint_alpha
			var sr: float = 3.2 if sin(ang) >= 0.0 else 2.2
			var star_poly := PackedVector2Array([
				star_pos + Vector2(0.0, -sr), star_pos + Vector2(sr * 0.4, -sr * 0.4),
				star_pos + Vector2(sr, 0.0), star_pos + Vector2(sr * 0.4, sr * 0.4),
				star_pos + Vector2(0.0, sr), star_pos + Vector2(-sr * 0.4, sr * 0.4),
				star_pos + Vector2(-sr, 0.0), star_pos + Vector2(-sr * 0.4, -sr * 0.4),
			])
			draw_colored_polygon(star_poly, star_col)
