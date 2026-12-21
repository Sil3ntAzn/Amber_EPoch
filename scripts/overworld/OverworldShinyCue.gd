class_name OverworldShinyCue
extends Node2D

## Let's Go-Style Overworld Shiny Presence Cue (res://scripts/overworld/OverworldShinyCue.gd).
## - Attaches a VisibleOnScreenNotifier2D child to an overworld wild Pokémon.
## - On `screen_entered`: plays MesozoicVFXManager.play_shiny_chime_sfx(-6.0) ONCE plus a
##   3-star nearest-neighbor pixel burst (#FFF6C4 -> #FFE14D).
## - Repeats 1 subtle nearest-neighbor pixel star glint every 2.6–4.2s while on screen,
##   pausing cleanly on `screen_exited`.

signal shiny_screen_burst_triggered(burst_count: int)
signal shiny_ambient_glint_triggered(glint_count: int)

const STAR_CORE_COLOR: Color = Color("#FFF6C4")
const STAR_RIM_COLOR: Color = Color("#FFE14D")
const GLINT_MIN_SEC: float = 2.6
const GLINT_MAX_SEC: float = 4.2
const OVERWORLD_CHIME_DB: float = -6.0

@export var is_shiny: bool = false
@export var notifier_rect: Rect2 = Rect2(-16.0, -24.0, 32.0, 32.0)

var notifier: VisibleOnScreenNotifier2D = null
var _glint_timer: Timer = null
var _star_tex: ImageTexture = null
var _overlay_layer: CanvasLayer = null
var _overlay_root: Node2D = null

var chime_played: bool = false
var is_on_screen: bool = false
var burst_count: int = 0
var glint_count: int = 0
var active_burst_stars: Array[Sprite2D] = []


func _exit_tree() -> void:
	if is_instance_valid(_overlay_layer):
		_overlay_layer.queue_free()
		_overlay_layer = null
		_overlay_root = null


func _resolve_hd2d_stage() -> Node:
	var cur: Node = get_parent()
	while cur != null:
		if "hd2d_stage" in cur:
			var stg: Variant = cur.get("hd2d_stage")
			if stg != null and is_instance_valid(stg) and (stg as Object).has_method("project_2d_pos_to_screen"):
				return stg as Node
		cur = cur.get_parent()
	return null


func _resolve_star_host_and_origin() -> Dictionary:
	var stg := _resolve_hd2d_stage()
	var parent_2d := get_parent() as Node2D
	if stg != null and is_instance_valid(parent_2d):
		if not is_instance_valid(_overlay_layer):
			_overlay_layer = CanvasLayer.new()
			_overlay_layer.name = "OverworldShinyCueOverlay_%d" % get_instance_id()
			_overlay_layer.layer = 35
			add_child(_overlay_layer)
			_overlay_root = Node2D.new()
			_overlay_root.name = "StarRoot"
			_overlay_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_overlay_layer.add_child(_overlay_root)
		var scr: Vector2 = stg.call("project_2d_pos_to_screen", parent_2d.position, 1.05) as Vector2
		return { "host": _overlay_root, "origin": scr.round(), "projected": true }
	return { "host": self, "origin": Vector2(0.0, -8.0), "projected": false }


func _ready() -> void:
	name = "OverworldShinyCue"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 20
	_star_tex = _build_pixel_star_7x7()

	notifier = get_node_or_null("ShinyOnScreenNotifier") as VisibleOnScreenNotifier2D
	if notifier == null:
		notifier = VisibleOnScreenNotifier2D.new()
		notifier.name = "ShinyOnScreenNotifier"
		add_child(notifier)
	notifier.rect = notifier_rect
	if not notifier.screen_entered.is_connected(_on_screen_entered):
		notifier.screen_entered.connect(_on_screen_entered)
	if not notifier.screen_exited.is_connected(_on_screen_exited):
		notifier.screen_exited.connect(_on_screen_exited)

	_glint_timer = Timer.new()
	_glint_timer.name = "OverworldShinyGlintTimer"
	_glint_timer.one_shot = true
	add_child(_glint_timer)
	_glint_timer.timeout.connect(_on_glint_timeout)

	if is_shiny and notifier.is_on_screen():
		call_deferred("_on_screen_entered")


func set_shiny_active(enabled: bool) -> void:
	is_shiny = enabled
	visible = enabled
	if not enabled:
		if is_instance_valid(_glint_timer):
			_glint_timer.stop()
		return
	if is_inside_tree() and is_instance_valid(notifier) and notifier.is_on_screen():
		_on_screen_entered()


func recheck_visibility() -> bool:
	## Re-evaluates VisibleOnScreenNotifier2D state (plus 3D HD-2D stage screen projection when
	## the 2D ysort layer is hidden beneath HD2DOverworldStage) so newly spawned shiny wild
	## creatures immediately trigger their chime & star burst when visible on screen.
	if not is_shiny or not is_inside_tree():
		return false
	visible = true
	if is_instance_valid(notifier) and notifier.is_on_screen():
		_on_screen_entered()
		return true
	var stg := _resolve_hd2d_stage()
	var parent_2d := get_parent() as Node2D
	if stg != null and is_instance_valid(parent_2d):
		var scr: Vector2 = stg.call("project_2d_pos_to_screen", parent_2d.position, 0.85) as Vector2
		var vp_rect := get_viewport_rect().grow(36.0)
		if vp_rect.has_point(scr):
			_on_screen_entered()
			return true
	return false


func _build_pixel_star_7x7() -> ImageTexture:
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rim_pixels: Array[Vector2i] = [
		Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 5), Vector2i(3, 6),
		Vector2i(0, 3), Vector2i(1, 3), Vector2i(5, 3), Vector2i(6, 3),
		Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4),
	]
	var core_pixels: Array[Vector2i] = [
		Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4),
		Vector2i(2, 3), Vector2i(4, 3),
	]
	for p in rim_pixels:
		img.set_pixelv(p, STAR_RIM_COLOR)
	for p in core_pixels:
		img.set_pixelv(p, STAR_CORE_COLOR)
	return ImageTexture.create_from_image(img)


func _on_screen_entered() -> void:
	if not is_shiny:
		return
	is_on_screen = true
	if not chime_played:
		chime_played = true
		MesozoicVFXManager.play_shiny_chime_sfx(OVERWORLD_CHIME_DB, self)
		trigger_on_screen_burst(0.0)
	_schedule_next_glint()


func _on_screen_exited() -> void:
	is_on_screen = false
	if is_instance_valid(_glint_timer):
		_glint_timer.stop()


func _schedule_next_glint() -> void:
	if not is_shiny or not is_on_screen or not is_instance_valid(_glint_timer):
		return
	_glint_timer.wait_time = randf_range(GLINT_MIN_SEC, GLINT_MAX_SEC)
	_glint_timer.start()


func _on_glint_timeout() -> void:
	if not is_shiny or not is_on_screen or not is_inside_tree():
		return
	spawn_ambient_glint()
	_schedule_next_glint()


func trigger_on_screen_burst(hold_peak_sec: float = 0.0) -> void:
	## Spawns the signature 3-star nearest-neighbor pixel burst (#FFF6C4 -> #FFE14D).
	if not is_inside_tree():
		return
	if _star_tex == null:
		_star_tex = _build_pixel_star_7x7()
	burst_count += 1
	active_burst_stars.clear()
	var info := _resolve_star_host_and_origin()
	var star_host: Node2D = info["host"] as Node2D
	var origin: Vector2 = info["origin"] as Vector2
	var offsets: Array[Vector2] = [
		Vector2(0.0, -18.0),
		Vector2(-15.0, -6.0),
		Vector2(15.0, -6.0),
	]
	for i in range(offsets.size()):
		var star := Sprite2D.new()
		star.name = "OverworldShinyBurstStar_%d" % i
		star.texture = _star_tex
		star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		star.position = origin.round()
		star.scale = Vector2(0.5, 0.5)
		star.z_index = 22
		star_host.add_child(star)
		active_burst_stars.append(star)

		var target_pos: Vector2 = (origin + offsets[i]).round()
		var tw := star.create_tween()
		tw.set_parallel(true)
		tw.tween_property(star, "position", target_pos, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(star, "scale", Vector2(1.45, 1.45), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(star):
				star.rotation = PI * 0.5
		).set_delay(0.12)
		if hold_peak_sec > 0.0:
			tw.chain().tween_interval(hold_peak_sec)
		else:
			tw.chain()
		tw.tween_property(star, "scale", Vector2.ZERO, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if is_instance_valid(star):
				active_burst_stars.erase(star)
				star.queue_free()
		)
	shiny_screen_burst_triggered.emit(burst_count)


func spawn_ambient_glint() -> Sprite2D:
	if not is_inside_tree():
		return null
	if _star_tex == null:
		_star_tex = _build_pixel_star_7x7()
	glint_count += 1
	var info := _resolve_star_host_and_origin()
	var star_host: Node2D = info["host"] as Node2D
	var origin: Vector2 = info["origin"] as Vector2
	var glint := Sprite2D.new()
	glint.name = "OverworldShinyAmbientGlint_%d" % glint_count
	glint.texture = _star_tex
	glint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	glint.position = (origin + Vector2(roundf(randf_range(-12.0, 12.0)), roundf(randf_range(-16.0, 2.0)))).round()
	glint.scale = Vector2(0.35, 0.35)
	glint.z_index = 21
	star_host.add_child(glint)
	var tw := glint.create_tween()
	tw.tween_property(glint, "scale", Vector2(1.1, 1.1), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(glint):
			glint.rotation = PI * 0.5
	)
	tw.tween_interval(0.10)
	tw.tween_property(glint, "scale", Vector2.ZERO, 0.14)
	tw.tween_callback(func() -> void:
		if is_instance_valid(glint):
			glint.queue_free()
	)
	shiny_ambient_glint_triggered.emit(glint_count)
	return glint
