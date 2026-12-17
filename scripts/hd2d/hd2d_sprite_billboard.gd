class_name HD2DSpriteBillboard
extends Node3D

## Crisp HD-2D Billboard Sprite3D Rig for characters (4x4 Gen 5 walk sheets)
## and 96x96 battle/follower creatures. Enforces TEXTURE_FILTER_NEAREST,
## ALPHA_CUT_DISCARD, real 3D lighting (shaded = true), and real 3D shadow casting.

var sprite: Sprite3D = null
var is_sheet_mode: bool = false
var target_height_m: float = 1.25
var base_modulate: Color = Color.WHITE

var _walk_timer: float = 0.0
var _walk_frame_idx: int = 0
var _facing_row: int = 0 # 0=down, 1=left, 2=right, 3=up
var _idle_t: float = 0.0
var _flash_t: float = 0.0
var _flash_col: Color = Color.WHITE
var _hop_y: float = 0.0
var _breathing_enabled: bool = false

const WALK_SEQUENCE: Array[int] = [0, 1, 2, 3]


func _init() -> void:
	sprite = Sprite3D.new()
	sprite.name = "HD2DSprite3D"
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold = 0.35
	sprite.shaded = true
	sprite.double_sided = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(sprite)


func set_character_role(role_hint: String, height_m: float = 1.22) -> bool:
	var path := BW2CharacterSprite.resolve_sheet_path(role_hint)
	if path.is_empty() or not ResourceLoader.exists(path):
		return false
	var tex := ResourceLoader.load(path) as Texture2D
	if tex == null:
		return false
	set_character_sheet(tex, height_m)
	return true


func set_character_sheet(tex: Texture2D, height_m: float = 1.22, hframes_cnt: int = 4, vframes_cnt: int = 4) -> void:
	if sprite == null or tex == null:
		return
	is_sheet_mode = true
	target_height_m = height_m
	sprite.texture = tex
	sprite.hframes = hframes_cnt
	sprite.vframes = vframes_cnt
	sprite.frame = 0
	var cell_h: float = maxf(1.0, float(tex.get_height()) / float(maxi(1, vframes_cnt)))
	sprite.pixel_size = height_m / cell_h
	# Anchor bottom feet cleanly on Y = 0
	sprite.offset = Vector2(0.0, cell_h * 0.48)
	_facing_row = 0
	_walk_frame_idx = 0
	_apply_sheet_frame()


func set_creature_texture(tex: Texture2D, height_m: float = 1.35, flip_h: bool = false, enable_breathing: bool = true) -> void:
	if sprite == null or tex == null:
		return
	is_sheet_mode = false
	target_height_m = height_m
	_breathing_enabled = enable_breathing
	sprite.hframes = 1
	sprite.vframes = 1
	sprite.frame = 0
	sprite.texture = tex
	sprite.flip_h = flip_h
	var tex_h: float = maxf(1.0, float(tex.get_height()))
	sprite.pixel_size = height_m / tex_h
	# Anchor bottom of sprite cleanly on ground plane Y = 0
	sprite.offset = Vector2(0.0, tex_h * 0.50)


func set_facing_dir(dir_2d: Vector2) -> void:
	if not is_sheet_mode or dir_2d.length_squared() < 0.01:
		return
	if absf(dir_2d.x) > absf(dir_2d.y):
		_facing_row = 2 if dir_2d.x > 0.0 else 1
	else:
		_facing_row = 0 if dir_2d.y >= 0.0 else 3
	_apply_sheet_frame()


func update_walk(dir_2d: Vector2, is_moving: bool, is_running: bool, delta: float) -> void:
	if dir_2d.length_squared() > 0.01:
		set_facing_dir(dir_2d)
	if is_moving and is_sheet_mode:
		var fps := 9.5 if is_running else 6.5
		_walk_timer += delta * fps
		if _walk_timer >= 1.0:
			_walk_timer = fmod(_walk_timer, 1.0)
			_walk_frame_idx = (_walk_frame_idx + 1) % WALK_SEQUENCE.size()
			_apply_sheet_frame()
		_hop_y = absf(sin(_walk_timer * PI)) * (0.06 if is_running else 0.03)
	else:
		_walk_timer = 0.0
		if _walk_frame_idx != 0:
			_walk_frame_idx = 0
			_apply_sheet_frame()
		_hop_y = move_toward(_hop_y, 0.0, delta * 1.4)
	if sprite != null:
		sprite.position.y = _hop_y


func trigger_flash(col: Color = Color(1.8, 1.8, 1.8, 1.0), dur: float = 0.14) -> void:
	_flash_col = col
	_flash_t = dur


func _apply_sheet_frame() -> void:
	if sprite == null or not is_sheet_mode:
		return
	var col_idx: int = WALK_SEQUENCE[_walk_frame_idx % WALK_SEQUENCE.size()]
	sprite.frame = clampi(_facing_row * sprite.hframes + col_idx, 0, sprite.hframes * sprite.vframes - 1)


func _process(delta: float) -> void:
	if sprite == null:
		return
	_idle_t += delta
	if _breathing_enabled and not is_sheet_mode:
		var breath := sin(_idle_t * 3.4) * 0.035
		sprite.scale = Vector3(1.0 - breath * 0.65, 1.0 + breath, 1.0)
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
		var w := clampf(_flash_t / 0.14, 0.0, 1.0)
		sprite.modulate = base_modulate.lerp(_flash_col, w)
	else:
		sprite.modulate = base_modulate
