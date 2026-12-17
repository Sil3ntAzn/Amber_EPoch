class_name BW2CharacterSprite
extends Node2D

## Crisp Gen 5 (Black 2 & White 2) 4-directional animated overworld character sprite
## backed by 4x4 walk sheets (row 0=down, 1=left, 2=right, 3=up; cols 0..3 = idle/stepA/idle/stepB).
## Renders a grounded elliptical drop shadow beneath the character's feet and enforces
## CanvasItem.TEXTURE_FILTER_NEAREST with zero programmer-art rectangles.

const SHEET_BY_ROLE: Dictionary = {
	"player_male": "res://assets/characters/bw2/player_male_walk.png",
	"player_female": "res://assets/characters/bw2/player_female_walk.png",
	"scout_a": "res://assets/characters/bw2/player_male_walk.png",
	"scout_b": "res://assets/characters/bw2/player_female_walk.png",
	"chrono_tech": "res://assets/characters/bw2/player_female_walk.png",
	"mom": "res://assets/characters/bw2/mom_walk.png",
	"professor": "res://assets/characters/bw2/professor_walk.png",
	"valencius": "res://assets/characters/bw2/professor_walk.png",
	"vex": "res://assets/characters/bw2/rival_vex_walk.png",
	"rival": "res://assets/characters/bw2/rival_vex_walk.png",
	"scout_male": "res://assets/characters/bw2/scout_male_walk.png",
	"scout_female": "res://assets/characters/bw2/scout_female_walk.png",
	"nurse": "res://assets/characters/bw2/med_nurse_walk.png",
	"ranger": "res://assets/characters/bw2/ranger_walk.png",
	"grunt": "res://assets/characters/bw2/syndicate_grunt_walk.png",
}

static var _sheet_cache: Dictionary = {}

@export var role_id: String = "player_male"
@export var target_height_px: float = 28.0
@export var walk_fps: float = 7.5
@export var run_fps: float = 11.5
@export var draw_shadow: bool = true

var _sprite: Sprite2D = null
var _facing: Vector2 = Vector2.DOWN
var _anim_t: float = 0.0
var _is_moving: bool = false
var _is_running: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_sprite()
	set_character_role(role_id)


func _ensure_sprite() -> void:
	if is_instance_valid(_sprite):
		return
	_sprite = Sprite2D.new()
	_sprite.name = "CharSprite2D"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.centered = true
	_sprite.hframes = 4
	_sprite.vframes = 4
	_sprite.frame_coords = Vector2i(0, 0)
	add_child(_sprite)


static func resolve_sheet_path(role_or_hint: String) -> String:
	var k := role_or_hint.strip_edges().to_lower()
	if SHEET_BY_ROLE.has(k):
		return str(SHEET_BY_ROLE[k])
	if k.contains("mom") or k.contains("guardian") or k.contains("wren"):
		return str(SHEET_BY_ROLE["mom"])
	if k.contains("prof") or k.contains("valenc"):
		return str(SHEET_BY_ROLE["professor"])
	if k.contains("vex") or k.contains("rival") or k.contains("vespera") or k.contains("marla"):
		return str(SHEET_BY_ROLE["vex"])
	if k.contains("nurse") or k.contains("med") or k.contains("heal"):
		return str(SHEET_BY_ROLE["nurse"])
	if k.contains("grunt") or k.contains("syndicate") or k.contains("siphoner"):
		return str(SHEET_BY_ROLE["grunt"])
	if k.contains("elena") or k.contains("mira") or k.contains("yara") or k.contains("mirei") or k.contains("mika") or k.contains("sera"):
		return str(SHEET_BY_ROLE["scout_female"])
	if k.contains("ranger") or k.contains("warden") or k.contains("bram") or k.contains("taro") or k.contains("garrick"):
		return str(SHEET_BY_ROLE["ranger"])
	if k.contains("scout") or k.contains("kian") or k.contains("ezra") or k.contains("researcher") or k.contains("guide"):
		return str(SHEET_BY_ROLE["scout_male"])
	return str(SHEET_BY_ROLE["scout_male"])


static func load_sheet(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _sheet_cache.has(path):
		return _sheet_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		if tex != null:
			_sheet_cache[path] = tex
			return tex
	return null


func set_character_role(role_or_hint: String) -> bool:
	role_id = role_or_hint
	var path := resolve_sheet_path(role_or_hint)
	return set_sheet_path(path)


func set_sheet_path(path: String) -> bool:
	_ensure_sprite()
	var tex := load_sheet(path)
	if tex == null:
		return false
	_sprite.texture = tex
	var frame_h := maxf(1.0, float(tex.get_height()) / 4.0)
	var sc := clampf(target_height_px / frame_h, 0.16, 1.5)
	_sprite.scale = Vector2(sc, sc)
	# Plant feet squarely on local (0, 2) above grounded elliptical shadow
	_sprite.offset = Vector2(0.0, -frame_h * 0.40)
	_update_frame()
	queue_redraw()
	return true


func has_valid_sheet() -> bool:
	return is_instance_valid(_sprite) and _sprite.texture != null


func update_locomotion(facing: Vector2, is_moving: bool, is_running: bool, delta: float) -> void:
	if facing.length_squared() > 0.01:
		_facing = facing.normalized()
	_is_moving = is_moving
	_is_running = is_running
	if _is_moving:
		var fps := run_fps if _is_running else walk_fps
		_anim_t += delta * fps
	else:
		_anim_t = 0.0
	_update_frame()


func set_facing_dir(facing: Vector2) -> void:
	if facing.length_squared() > 0.01:
		_facing = facing.normalized()
	_update_frame()


func _facing_to_row() -> int:
	if absf(_facing.x) > absf(_facing.y):
		return 1 if _facing.x < 0.0 else 2
	return 3 if _facing.y < 0.0 else 0


func _update_frame() -> void:
	if not is_instance_valid(_sprite) or _sprite.texture == null:
		return
	var row := _facing_to_row()
	var col := (int(floor(_anim_t)) % 4) if _is_moving else 0
	_sprite.frame_coords = Vector2i(col, row)
	# Subtle Gen 5 crisp step bounce while walking/running
	if _is_moving:
		var step_bob := -1.5 if (col == 1 or col == 3) else 0.0
		_sprite.position.y = step_bob
	else:
		_sprite.position.y = 0.0


func _draw() -> void:
	if not draw_shadow:
		return
	# Crisp grounded Gen 5 elliptical contact shadow
	var pts := PackedVector2Array()
	var rx := 7.5
	var ry := 3.2
	for i in range(16):
		var a := float(i) / 16.0 * TAU
		pts.append(Vector2(cos(a) * rx, 3.0 + sin(a) * ry))
	draw_colored_polygon(pts, Color(0.03, 0.05, 0.09, 0.42))
