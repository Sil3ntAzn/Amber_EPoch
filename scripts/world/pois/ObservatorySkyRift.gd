class_name ObservatorySkyRift
extends Node2D

## Persistent Post-Act 3 Jagged Violet-Gold Sky Rift above Worldhearth Observatory
## (res://scripts/world/pois/ObservatorySkyRift.gd).
##
## Active whenever GameState.rift_capacitor_shattered == true AND
## GameState.side_story_progress["fractured_sky"] < 4.
## Automatically snaps shut (vertical pinch -> horizontal pixel star -> vanish)
## the moment Step 4 completes!
##
## STRICT GLOBAL STANDARDS:
##  - TEXTURE_FILTER_NEAREST enforced on the rift node and falling golden pixel motes.
##  - Stepped 6-FPS pulse cadence for authentic Gen 5 pixel-art timing.

signal sky_rift_sealed

@export var rift_z_index: int = 25

var _is_active: bool = false
var _pulse_time: float = 0.0
var _motes: CPUParticles2D = null

# Jagged diamond vertices (pixel-snapped, relative to node origin)
static var OUTER_RIM: PackedVector2Array = PackedVector2Array([
	Vector2(0, -28), Vector2(18, -10), Vector2(46, -2),
	Vector2(20, 9), Vector2(0, 26), Vector2(-20, 9),
	Vector2(-46, -2), Vector2(-18, -10),
])
static var MID_BAND: PackedVector2Array = PackedVector2Array([
	Vector2(0, -20), Vector2(13, -7), Vector2(34, -1),
	Vector2(14, 6), Vector2(0, 18), Vector2(-14, 6),
	Vector2(-34, -1), Vector2(-13, -7),
])
static var CORE_VOID: PackedVector2Array = PackedVector2Array([
	Vector2(0, -12), Vector2(8, -4), Vector2(22, 0),
	Vector2(8, 4), Vector2(0, 10), Vector2(-8, 4),
	Vector2(-22, 0), Vector2(-8, -4),
])


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = rift_z_index
	_build_motes()
	refresh_rift_state()


func is_rift_active() -> bool:
	return _is_active


func refresh_rift_state() -> void:
	var shattered: bool = (GameState != null and GameState.rift_capacitor_shattered)
	var fractured_step: int = int(GameState.side_story_progress.get("fractured_sky", 0)) if GameState != null else 0
	_is_active = shattered and (fractured_step < 4 or SideStoryManager.has_pending_fractured_sky_climax())

	visible = _is_active
	if _is_active:
		scale = Vector2(0.82, 0.66)
	set_process(_is_active)
	if is_instance_valid(_motes):
		_motes.emitting = _is_active
	queue_redraw()


func _process(delta: float) -> void:
	# Auto-seal if Step 4 completes while the player is in the Observatory
	var fractured_step: int = int(GameState.side_story_progress.get("fractured_sky", 0)) if GameState != null else 0
	if fractured_step >= 4 and not SideStoryManager.has_pending_fractured_sky_climax():
		seal_sky_rift()
		return

	_pulse_time += delta
	# Stepped 6-FPS pulse so it reads as authentic pixel art
	var stepped_t := floorf(_pulse_time * 6.0) / 6.0
	var s := 1.0 + sin(stepped_t * 3.5) * 0.06
	scale = Vector2(0.82, 0.66) * s
	queue_redraw()


func _draw() -> void:
	if not _is_active:
		return

	var shimmer := 0.5 + 0.5 * sin(floorf(_pulse_time * 6.0) * 0.6)
	var rim_col := Color("#E040FB").lerp(Color("#FFBE3B"), shimmer)
	var mid_col := Color("#63E2FF").lerp(Color("#E040FB"), shimmer)

	draw_colored_polygon(OUTER_RIM, rim_col)
	draw_colored_polygon(MID_BAND, mid_col)
	draw_colored_polygon(CORE_VOID, Color("#1B0B2E"))


func seal_sky_rift() -> void:
	if not _is_active:
		return
	_is_active = false
	set_process(false)
	if is_instance_valid(_motes):
		_motes.emitting = false

	# Snap shut vertically, then horizontally into a single pixel star
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.25, 0.08), 0.22).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "scale", Vector2.ZERO, 0.16).set_trans(Tween.TRANS_BACK)
	await tw.finished
	visible = false
	sky_rift_sealed.emit()


func _build_motes() -> void:
	_motes = CPUParticles2D.new()
	_motes.name = "SkyRiftMotes"
	_motes.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_motes.amount = 10
	_motes.lifetime = 1.6
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_motes.emission_rect_extents = Vector2(36.0, 10.0)
	_motes.gravity = Vector2(0.0, 14.0)
	_motes.scale_amount_min = 2.0
	_motes.scale_amount_max = 2.0
	_motes.color = Color("#FFBE3B")
	add_child(_motes)
