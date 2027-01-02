class_name BattleCamera
extends Camera3D

## Dynamic Midpoint-Tracking HD-2D Broadcast Camera for Spacious PB Ranked Stadium Arenas.
## Smoothly tracks the live midpoint between all active fighters, dynamically adjusts
## camera distance & telephoto FOV based on fighter separation (zooming in during close
## melee clashes and pulling back during long-range dashes/projectiles/2v2), clamps
## cleanly within the stadium backdrop bounds, and applies hit-scaled 0.12s micro-shake.

@export var min_fov: float = 30.5
@export var max_fov: float = 40.5
@export var min_dist_z: float = 14.8
@export var max_dist_z: float = 24.4
@export var min_height_y: float = 10.2
@export var max_height_y: float = 16.4
@export var track_lerp_speed: float = 6.2
@export var calm_lerp_speed: float = 3.8

# Outer arena clamping bounds so the camera never clips into bleachers or cliff walls
@export var max_pan_x: float = 12.2
@export var min_pan_z: float = -4.2
@export var max_pan_z: float = 5.4

var last_tracked_midpoint: Vector3 = Vector3.ZERO
var last_fighter_span: float = 8.8

var _base_pos: Vector3 = Vector3(0.0, 12.4, 18.2)
var _smooth_look_at: Vector3 = Vector3(0.0, 0.50, -0.60)
var _impact_zoom: float = 0.0
var _impact_zoom_hold: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.12
var _shake_intensity: float = 0.0
var _shake_dir: Vector3 = Vector3.ZERO
var _catch_focus_active: bool = false
var _catch_focus_target: Vector3 = Vector3.ZERO
var _catch_push_weight: float = 0.0
var _initialized: bool = false


func _ready() -> void:
	fov = 34.0
	near = 0.2
	far = 160.0
	reset_default_framing()


func reset_default_framing() -> void:
	_initialized = false
	_impact_zoom = 0.0
	_impact_zoom_hold = 0.0
	_shake_timer = 0.0
	_shake_intensity = 0.0
	_shake_dir = Vector3.ZERO
	_catch_focus_active = false
	_catch_focus_target = Vector3.ZERO
	_catch_push_weight = 0.0
	last_tracked_midpoint = Vector3.ZERO
	last_fighter_span = 8.8
	_base_pos = Vector3(0.0, 12.4, 18.2)
	_smooth_look_at = Vector3(0.0, 0.50, -0.60)
	fov = 34.0
	position = _base_pos
	look_at(_smooth_look_at, Vector3.UP)


func trigger_micro_shake(intensity: float = 0.18, duration: float = 0.12, kick_dir: Vector2 = Vector2.ZERO) -> void:
	if TrainerSettings != null:
		if not TrainerSettings.screen_shake_enabled or TrainerSettings.calm_camera:
			return
	var clamped_int := clampf(intensity, 0.04, 0.65)
	var clamped_dur := clampf(duration, 0.06, 0.32)
	if _shake_timer <= 0.0 or clamped_int >= _shake_intensity * 0.85:
		_shake_intensity = clamped_int
		_shake_duration = clamped_dur
		_shake_timer = clamped_dur
		if kick_dir.length_squared() > 0.0001:
			var nd := kick_dir.normalized()
			_shake_dir = Vector3(nd.x, 0.16, nd.y * 0.45).normalized()
		else:
			_shake_dir = Vector3.ZERO


func get_last_shake_dir() -> Vector3:
	return _shake_dir


func add_impact_zoom(amount: float = 0.45) -> void:
	if TrainerSettings != null and TrainerSettings.calm_camera:
		return
	_impact_zoom = minf(1.30, _impact_zoom + maxf(0.0, amount))


func trigger_zoom_beat(amount: float = 0.55, hold_sec: float = 0.08) -> void:
	## Dynamic combat camera zoom beat: punches FOV/distance inward for a tactile hold window,
	## then springs smoothly back out on crits, Perfect Parries, Tag-In Momentum, and KO finishers!
	if TrainerSettings != null and TrainerSettings.calm_camera:
		return
	_impact_zoom = clampf(maxf(_impact_zoom, amount), 0.0, 1.35)
	_impact_zoom_hold = maxf(_impact_zoom_hold, clampf(hold_sec, 0.03, 0.22))


func set_catch_camera_focus(active: bool, target_xz: Vector2 = Vector2.ZERO) -> void:
	## Smooth, tween-free subtle camera push-in during Pokéball suspense shakes.
	## Self-relaxing via update_tracking() so it can NEVER leave a stuck camera tween!
	_catch_focus_active = active
	if active:
		_catch_focus_target = Vector3(target_xz.x, 0.65, target_xz.y)


func is_catch_camera_focused() -> bool:
	return _catch_focus_active or _catch_push_weight > 0.02


func is_shaking() -> bool:
	return _shake_timer > 0.0 and _shake_intensity > 0.001


func update_tracking(
	delta: float,
	fighters: Array[BattleFighterNode],
	is_doubles: bool = false,
	cam_mode: String = "side",
	calm: bool = false,
	focused_p: BattleFighterNode = null,
	targeted_e: BattleFighterNode = null
) -> void:
	if _impact_zoom_hold > 0.0:
		_impact_zoom_hold = maxf(0.0, _impact_zoom_hold - delta)
	elif _impact_zoom > 0.004:
		_impact_zoom = lerpf(_impact_zoom, 0.0, clampf(delta * 5.2, 0.0, 1.0))
		if _impact_zoom < 0.005:
			_impact_zoom = 0.0
	var target_catch_w: float = 1.0 if (_catch_focus_active and not calm) else 0.0
	_catch_push_weight = move_toward(_catch_push_weight, target_catch_w, delta * (2.2 if _catch_focus_active else 3.4))
	if calm:
		_shake_timer = 0.0
		_shake_intensity = 0.0
		_impact_zoom = 0.0
		_impact_zoom_hold = 0.0
		_catch_push_weight = 0.0

	var desired_pos := Vector3(0.0, 12.4, 18.2)
	var desired_look := Vector3(0.0, 0.50, -0.60)
	var desired_fov := 34.0

	if cam_mode == "classic_turn_based":
		# Level the court's horizon. Depth comes from the two footprints,
		# so the pads stay horizontal and moves travel across the screen.
		# Keep the foreground feet above the command dock at y=166.
		var is_trio_boss := false
		for ft in fighters:
			if is_instance_valid(ft) and ft.is_unified_trio_part:
				is_trio_boss = true
				break
		last_tracked_midpoint = Vector3(0.0, 0.0, 0.0)
		last_fighter_span = 10.6 if is_trio_boss else (8.4 if is_doubles else 7.2)
		if is_trio_boss:
			# Pull back & lift look target slightly so the 5.05m 3-headed Kaiju + lock reticle sit cleanly
			# below the top-right Triad HP panel & utility bar while keeping the player's back sprite foreground!
			desired_pos = Vector3(-4.85, 7.10, 17.65) - Vector3(0.0, _impact_zoom * 0.45, _impact_zoom * 0.90)
			desired_look = Vector3(0.95, 1.75, -0.30)
			desired_fov = clampf(36.8 - _impact_zoom * 1.4, min_fov, max_fov)
		elif is_doubles:
			desired_pos = Vector3(0.0, 5.85, 14.25) - Vector3(0.0, _impact_zoom * 0.22, _impact_zoom * 0.42)
			desired_look = Vector3(0.0, 0.22, 0.0)
			desired_fov = clampf(35.0 - _impact_zoom * 1.4, min_fov, max_fov)
		else:
			desired_pos = Vector3(0.0, 3.84, 12.86) - Vector3(0.0, _impact_zoom * 0.20, _impact_zoom * 0.40)
			desired_look = Vector3(0.0, 0.34, 0.0)
			desired_fov = clampf(34.8 - _impact_zoom * 1.4, min_fov, max_fov)
	elif cam_mode == "behind" and is_instance_valid(focused_p) and is_instance_valid(targeted_e):
		var p3 := Vector3(focused_p.arena_pos_xz.x, 0.0, focused_p.arena_pos_xz.y)
		var e3 := Vector3(targeted_e.arena_pos_xz.x, 0.0, targeted_e.arena_pos_xz.y)
		var sep := p3.distance_to(e3)
		last_tracked_midpoint = p3.lerp(e3, 0.5)
		last_fighter_span = maxf(2.0, sep)
		var to_e := e3 - p3
		to_e.y = 0.0
		var fwd := to_e.normalized() if to_e.length_squared() > 0.01 else Vector3.RIGHT
		var right_v := Vector3(-fwd.z, 0.0, fwd.x)
		var back_dist: float = clampf(7.8 + sep * 0.22 + (1.6 if is_doubles else 0.0) - _impact_zoom * 0.9, 6.8, 13.5)
		var cam_h: float = 5.2 if is_doubles else 4.5
		desired_pos = p3 - fwd * back_dist + right_v * 1.45 + Vector3(0.0, cam_h, 0.0)
		desired_pos.x = clampf(desired_pos.x, -max_pan_x * 1.35, max_pan_x * 1.35)
		desired_pos.z = clampf(desired_pos.z, -11.5, 22.0)
		desired_look = p3.lerp(e3, 0.55) + Vector3(0.0, 0.80, 0.0)
		desired_fov = clampf(lerpf(35.0, 41.0, clampf((sep - 4.0) / 14.0, 0.0, 1.0)) - _impact_zoom * 1.8, min_fov, max_fov)
	else:
		# Spacious PB Ranked Broadcast Telephoto Camera:
		# Tracks live fighter midpoint & smoothly zooms in on melee clashes / pulls back on long-range kiting!
		var min_x := 999.0
		var max_x := -999.0
		var min_z := 999.0
		var max_z := -999.0
		var alive_cnt := 0
		for f in fighters:
			if is_instance_valid(f) and f.is_alive():
				min_x = minf(min_x, f.arena_pos_xz.x)
				max_x = maxf(max_x, f.arena_pos_xz.x)
				min_z = minf(min_z, f.arena_pos_xz.y)
				max_z = maxf(max_z, f.arena_pos_xz.y)
				alive_cnt += 1

		var mid := Vector3((min_x + max_x) * 0.5, 0.0, (min_z + max_z) * 0.5) if alive_cnt > 0 else Vector3.ZERO
		var span := Vector2(max_x - min_x, max_z - min_z).length() if alive_cnt > 1 else 7.8
		last_tracked_midpoint = mid
		last_fighter_span = span

		# Normalized distance factor across the expanded 2.25x stadium (3.0m melee -> 22.0m full-court)
		var t_span := clampf((span - 3.0) / 17.5, 0.0, 1.0)
		var doubles_z := 1.85 if is_doubles else 0.0
		var doubles_y := 1.25 if is_doubles else 0.0
		var doubles_fov := 2.0 if is_doubles else 0.0

		var zoom_z := lerpf(min_dist_z, max_dist_z, t_span) + doubles_z - _impact_zoom * 1.05
		var zoom_y := lerpf(min_height_y, max_height_y, t_span) + doubles_y - _impact_zoom * 0.68
		desired_fov = clampf(lerpf(min_fov, max_fov, t_span) + doubles_fov - _impact_zoom * 1.65, min_fov - 1.5, max_fov + 2.5)

		# Keep camera pan tightly inside the outer stadium rim so walls/bleachers never clip!
		var pan_x := clampf(mid.x * 0.62, -max_pan_x, max_pan_x)
		var pan_z := clampf(mid.z * 0.48, min_pan_z, max_pan_z)
		# Reveal the habitat behind a close duel. Restore the broadcast
		# angle for doubles, long throws and fights near the rail.
		var vista := (1.0-smoothstep(7.,15.,span))*(1.0-smoothstep(1.,5.,absf(mid.z))) if alive_cnt==2 and not is_doubles else 0.
		desired_pos = Vector3(pan_x, zoom_y - vista*2.1, pan_z + zoom_z + vista*.85)
		desired_look = Vector3(
			clampf(mid.x * 0.68, -max_pan_x, max_pan_x),
			# At the far rail follow the fighters, keeping their heads below
			# the status bars. Keep the camera body inside the stadium.
			0.50 + 0.52 * smoothstep(0.0, 6.0, -mid.z),
			# Keep the near rail feet above the real-time move dock.
			clampf(mid.z * (0.98 if mid.z < 0.0 else 0.64) - 0.33 + maxf(0.0, max_z - 3.0) * 0.46, -8.4, 9.0)
		)

	# Apply subtle, smooth push-in toward the shaking Pokéball during capture suspense
	if _catch_push_weight > 0.004:
		var cw := ease(_catch_push_weight, -1.6)
		var focus_pt := _catch_focus_target
		var catch_look := desired_look.lerp(Vector3(clampf(focus_pt.x * 0.78, -max_pan_x, max_pan_x), 0.62, clampf(focus_pt.z * 0.65 - 0.35, -7.2, 5.2)), 0.55 * cw)
		var push_dir := (catch_look - desired_pos).normalized()
		desired_pos = desired_pos + push_dir * (2.65 * cw)
		desired_look = catch_look
		desired_fov = lerpf(desired_fov, maxf(min_fov - 1.0, desired_fov - 3.6), cw)

	# Smoothly glide base camera position, look target & telephoto FOV
	var spd: float = calm_lerp_speed if calm else track_lerp_speed
	var alpha: float = clampf(delta * spd, 0.0, 1.0) if (_initialized and delta > 0.0) else 1.0
	_base_pos = _base_pos.lerp(desired_pos, alpha)
	_smooth_look_at = _smooth_look_at.lerp(desired_look, alpha)
	fov = lerpf(fov, desired_fov, alpha)
	_initialized = true

	# Crisp directional kick-and-rebound + hit-scaled micro-screen-shake applied cleanly on top of base tracking
	var final_pos := _base_pos
	if _shake_timer > 0.0 and not calm:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay := clampf(_shake_timer / maxf(0.01, _shake_duration), 0.0, 1.0)
		var amp := _shake_intensity * decay
		if _shake_dir.length_squared() > 0.01:
			var progress := 1.0 - decay
			var dir_wave := sin(progress * PI * 2.5) * decay
			final_pos += _shake_dir * (_shake_intensity * 1.18 * dir_wave)
			final_pos += Vector3(
				randf_range(-amp * 0.42, amp * 0.42),
				randf_range(-amp * 0.38, amp * 0.38),
				randf_range(-amp * 0.18, amp * 0.18)
			)
		else:
			final_pos += Vector3(
				randf_range(-amp, amp),
				randf_range(-amp * 0.78, amp * 0.78),
				randf_range(-amp * 0.30, amp * 0.30)
			)

	var look_pt := _smooth_look_at
	if final_pos.distance_squared_to(look_pt) < 0.05:
		look_pt = final_pos + Vector3(0.0, -1.0, -2.0)
	position = final_pos
	look_at(look_pt, Vector3.UP)
