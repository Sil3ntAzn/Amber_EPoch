class_name OverworldAtmosphere
extends Node2D

## Gen 5 Paleo-Tech Day/Night Cycle & Ambient Wildlife Controller (res://overworld/overworld_atmosphere.gd).
## Attachable to any outdoor overworld scene with era_theme = "Triassic" | "Jurassic" | "Cretaceous".
## Drives a child CanvasModulate across Dawn / Day / Dusk / Night (real system clock or fast cycle)
## and spawns lightweight, non-colliding procedural ambient particles & gliding wildlife shadows:
##  - Triassic: Slow drifting volcanic ash + occasional distant ember sparks
##  - Jurassic: Drifting golden canopy pollen (Day) transitioning to glowing cyan fireflies (Dusk/Night)
##  - Cretaceous: High-altitude wind streaks + occasional distant pterosaur shadow gliding across ground

signal phase_changed(new_phase: String)
signal pterosaur_flyby_started

const PHASE_COLORS: Dictionary = {
	"Dawn":  Color(0.96, 0.80, 0.72, 1.0),
	"Day":   Color(1.00, 1.00, 1.00, 1.0),
	"Dusk":  Color(0.94, 0.72, 0.58, 1.0),
	"Night": Color(0.46, 0.56, 0.78, 1.0),
}

const ERA_TINTS: Dictionary = {
	"Triassic":   Color(1.03, 0.97, 0.92, 1.0),
	"Jurassic":   Color(0.96, 1.02, 0.96, 1.0),
	"Cretaceous": Color(0.94, 0.98, 1.04, 1.0),
}

@export_enum("Triassic", "Jurassic", "Cretaceous") var era_theme: String = "Triassic"
@export var use_real_system_clock: bool = false
@export var cycle_minutes: float = 12.0
@export_range(0.0, 1.0) var normalized_time_of_day: float = 0.42
@export var effect_area_size: Vector2 = Vector2(440.0, 280.0)
@export var pterosaur_interval_sec: float = 11.0

var canvas_modulate: CanvasModulate = null
var current_phase: String = "Day"

var _primary_particles: CPUParticles2D = null
var _secondary_particles: CPUParticles2D = null
var _pterosaur_timer: float = 4.0
var _pterosaur_active: bool = false
var _pterosaur_pos: Vector2 = Vector2.ZERO
var _pterosaur_vel: Vector2 = Vector2.ZERO
var _pterosaur_wing_t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 40
	_ensure_canvas_modulate()
	_rebuild_era_particles()
	if use_real_system_clock:
		_sync_to_system_clock()
	_apply_time_of_day(true)


func set_era_theme(theme_name: String) -> void:
	var clean := theme_name.strip_edges().capitalize()
	if not ERA_TINTS.has(clean):
		clean = "Triassic"
	if era_theme == clean and is_instance_valid(_primary_particles):
		return
	era_theme = clean
	_rebuild_era_particles()
	_apply_time_of_day(false)


func set_time_of_day(t_norm: float) -> void:
	normalized_time_of_day = fposmod(t_norm, 1.0)
	_apply_time_of_day(false)


func get_current_phase() -> String:
	return current_phase


func get_modulate_color() -> Color:
	return canvas_modulate.color if is_instance_valid(canvas_modulate) else Color.WHITE


func is_firefly_mode_active() -> bool:
	return era_theme == "Jurassic" and is_instance_valid(_secondary_particles) and _secondary_particles.emitting


func is_pollen_mode_active() -> bool:
	return era_theme == "Jurassic" and is_instance_valid(_primary_particles) and _primary_particles.emitting


func spawn_pterosaur_flyby() -> void:
	_pterosaur_active = true
	_pterosaur_wing_t = 0.0
	var half := effect_area_size * 0.5
	_pterosaur_pos = Vector2(-half.x - 42.0, randf_range(-half.y * 0.45, half.y * 0.20))
	_pterosaur_vel = Vector2(randf_range(76.0, 108.0), randf_range(16.0, 30.0))
	pterosaur_flyby_started.emit()
	queue_redraw()


func _process(delta: float) -> void:
	if use_real_system_clock:
		_sync_to_system_clock()
	else:
		var cycle_secs: float = maxf(10.0, cycle_minutes * 60.0)
		normalized_time_of_day = fposmod(normalized_time_of_day + delta / cycle_secs, 1.0)

	_apply_time_of_day(false)

	if era_theme == "Cretaceous":
		if _pterosaur_active:
			_pterosaur_pos += _pterosaur_vel * delta
			_pterosaur_wing_t += delta * 6.5
			if _pterosaur_pos.x > effect_area_size.x * 0.5 + 64.0:
				_pterosaur_active = false
				_pterosaur_timer = pterosaur_interval_sec
			queue_redraw()
		else:
			_pterosaur_timer -= delta
			if _pterosaur_timer <= 0.0:
				spawn_pterosaur_flyby()


func _sync_to_system_clock() -> void:
	var dt := Time.get_time_dict_from_system()
	var total_sec: float = float(int(dt.get("hour", 12)) * 3600 + int(dt.get("minute", 0)) * 60 + int(dt.get("second", 0)))
	normalized_time_of_day = clampf(total_sec / 86400.0, 0.0, 0.9999)


func _ensure_canvas_modulate() -> void:
	canvas_modulate = get_node_or_null("DayNightModulate") as CanvasModulate
	if canvas_modulate == null:
		canvas_modulate = CanvasModulate.new()
		canvas_modulate.name = "DayNightModulate"
		add_child(canvas_modulate)


func _compute_phase_and_color(t: float) -> Dictionary:
	var phase: String = "Day"
	var col: Color = PHASE_COLORS["Day"] as Color

	if t >= 0.20 and t < 0.32:
		phase = "Dawn"
		var u := (t - 0.20) / 0.12
		if u < 0.5:
			col = (PHASE_COLORS["Night"] as Color).lerp(PHASE_COLORS["Dawn"] as Color, u * 2.0)
		else:
			col = (PHASE_COLORS["Dawn"] as Color).lerp(PHASE_COLORS["Day"] as Color, (u - 0.5) * 2.0)
	elif t >= 0.32 and t < 0.70:
		phase = "Day"
		col = PHASE_COLORS["Day"] as Color
	elif t >= 0.70 and t < 0.82:
		phase = "Dusk"
		var u := (t - 0.70) / 0.12
		if u < 0.5:
			col = (PHASE_COLORS["Day"] as Color).lerp(PHASE_COLORS["Dusk"] as Color, u * 2.0)
		else:
			col = (PHASE_COLORS["Dusk"] as Color).lerp(PHASE_COLORS["Night"] as Color, (u - 0.5) * 2.0)
	else:
		phase = "Night"
		col = PHASE_COLORS["Night"] as Color

	var era_tint: Color = ERA_TINTS.get(era_theme, Color.WHITE) as Color
	var blended := Color(
		clampf(col.r * era_tint.r, 0.0, 1.0),
		clampf(col.g * era_tint.g, 0.0, 1.0),
		clampf(col.b * era_tint.b, 0.0, 1.0),
		1.0
	)
	return { "phase": phase, "color": blended }


func _apply_time_of_day(force_emit: bool) -> void:
	var res := _compute_phase_and_color(normalized_time_of_day)
	var new_phase := str(res["phase"])
	if is_instance_valid(canvas_modulate):
		canvas_modulate.color = res["color"] as Color

	# Jurassic transitions smoothly between golden canopy pollen (Dawn/Day) & cyan fireflies (Dusk/Night)
	if era_theme == "Jurassic":
		var night_like := (new_phase == "Dusk" or new_phase == "Night")
		if is_instance_valid(_primary_particles):
			_primary_particles.emitting = not night_like
		if is_instance_valid(_secondary_particles):
			_secondary_particles.emitting = night_like

	if force_emit or new_phase != current_phase:
		current_phase = new_phase
		phase_changed.emit(current_phase)


func _clear_particles() -> void:
	if is_instance_valid(_primary_particles):
		_primary_particles.queue_free()
		_primary_particles = null
	if is_instance_valid(_secondary_particles):
		_secondary_particles.queue_free()
		_secondary_particles = null


func _rebuild_era_particles() -> void:
	_clear_particles()
	var ext := effect_area_size * 0.5

	match era_theme:
		"Jurassic":
			# Primary: Golden canopy pollen (Day/Dawn)
			_primary_particles = _make_particle_emitter("CanopyPollen", ext, 22, 3.2)
			_primary_particles.direction = Vector2(0.45, 0.85)
			_primary_particles.spread = 32.0
			_primary_particles.initial_velocity_min = 6.0
			_primary_particles.initial_velocity_max = 16.0
			_primary_particles.scale_amount_min = 1.5
			_primary_particles.scale_amount_max = 2.6
			_primary_particles.color = Color(1.0, 0.90, 0.42, 0.68)
			add_child(_primary_particles)

			# Secondary: Glowing cyan fireflies (Dusk/Night)
			_secondary_particles = _make_particle_emitter("CyanFireflies", ext, 18, 2.8)
			_secondary_particles.direction = Vector2(0.0, -1.0)
			_secondary_particles.spread = 180.0
			_secondary_particles.initial_velocity_min = 5.0
			_secondary_particles.initial_velocity_max = 14.0
			_secondary_particles.scale_amount_min = 1.8
			_secondary_particles.scale_amount_max = 3.2
			_secondary_particles.color = Color(0.24, 0.98, 1.0, 0.88)
			add_child(_secondary_particles)

		"Cretaceous":
			# High-altitude storm wind streaks
			_primary_particles = _make_particle_emitter("WindStreaks", ext, 26, 1.1)
			_primary_particles.direction = Vector2(-1.0, 0.14)
			_primary_particles.spread = 6.0
			_primary_particles.initial_velocity_min = 115.0
			_primary_particles.initial_velocity_max = 180.0
			_primary_particles.scale_amount_min = 1.2
			_primary_particles.scale_amount_max = 2.2
			_primary_particles.color = Color(0.76, 0.90, 1.0, 0.46)
			add_child(_primary_particles)
			_pterosaur_timer = 3.5

		_: # Triassic
			# Slow drifting volcanic ash
			_primary_particles = _make_particle_emitter("VolcanicAsh", ext, 24, 3.6)
			_primary_particles.direction = Vector2(-0.35, 1.0)
			_primary_particles.spread = 24.0
			_primary_particles.initial_velocity_min = 8.0
			_primary_particles.initial_velocity_max = 18.0
			_primary_particles.scale_amount_min = 1.2
			_primary_particles.scale_amount_max = 2.4
			_primary_particles.color = Color(0.76, 0.72, 0.70, 0.48)
			add_child(_primary_particles)

			# Occasional rising volcanic ember sparks
			_secondary_particles = _make_particle_emitter("DistantEmbers", ext, 10, 2.2)
			_secondary_particles.direction = Vector2(0.20, -1.0)
			_secondary_particles.spread = 22.0
			_secondary_particles.initial_velocity_min = 16.0
			_secondary_particles.initial_velocity_max = 34.0
			_secondary_particles.scale_amount_min = 1.4
			_secondary_particles.scale_amount_max = 2.6
			_secondary_particles.color = Color(1.0, 0.50, 0.16, 0.82)
			add_child(_secondary_particles)


func _make_particle_emitter(node_name: String, extents: Vector2, amt: int, life: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = node_name
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = extents
	p.gravity = Vector2.ZERO
	p.amount = amt
	p.lifetime = life
	p.preprocess = life * 0.5
	p.emitting = true
	return p


func _draw() -> void:
	if era_theme != "Cretaceous" or not _pterosaur_active:
		return
	# Distant pterosaur ground shadow silhouette gliding overhead
	var flap: float = sin(_pterosaur_wing_t) * 6.0
	var c := _pterosaur_pos
	var shadow_col := Color(0.04, 0.07, 0.12, 0.34)
	var body := PackedVector2Array([
		c + Vector2(16.0, 0.0),          # Beak tip
		c + Vector2(3.0, -4.0),
		c + Vector2(-12.0, -24.0 + flap),# Left wingtip
		c + Vector2(-6.0, -2.0),
		c + Vector2(-16.0, 0.0),         # Crest / tail
		c + Vector2(-6.0, 2.0),
		c + Vector2(-12.0, 24.0 - flap), # Right wingtip
		c + Vector2(3.0, 4.0),
	])
	draw_colored_polygon(body, shadow_col)
