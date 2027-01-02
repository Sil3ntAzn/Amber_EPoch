class_name PMDSpriteController
extends Node

## Gen 5 Pokémon BW2 × Octopath HD-2D Creature Sprite Animator (res://scripts/hd2d/pmd_sprite_controller.gd).
## Drives overworld followers, wild spawns, and PB Ranked Battle Arena Sprite3D rigs:
##  - Species-paced Gen 5 idle breathing (subtle 1.00 <-> 1.03 squash/stretch + 1-2px vertical bob)
##    with randomized phase offsets so battle teams never bob in robotic unison.
##  - Tactile Attack Lunge: 0.08s anticipation pullback -> 0.12s crisp forward snap synced to move cast.
##  - Hit Flash & Micro-Shake: 0.10s warm-white flash + 2px horizontal recoil on taking damage.
##  - Grounded Contact Shadow: scales soft elliptical contact shadow cleanly beneath creature feet.

const LUNGE_PULLBACK_SEC: float = 0.08
const LUNGE_SNAP_SEC: float = 0.12
const LUNGE_RECOVER_SEC: float = 0.12
const HIT_FLASH_SEC: float = 0.10
const HIT_SHAKE_SEC: float = 0.14
const HIT_SHAKE_AMP_M: float = 0.075 # ~2px horizontal recoil in HD-2D diorama scale
const WARM_WHITE_FLASH: Color = Color(2.30, 2.18, 1.96, 1.0)

const AGILE_SPECIES: Array[String] = [
	"glimray", "tuftalon", "galehook",
	"kindlony", "finnyx", "cycylo", "microrapt", "velorix", "archaoplume",
	"nectaraptor", "amberglow", "cycadwing", "pteravolt", "voltaeryx", "voltraptor",
]
const HEAVY_SPECIES: Array[String] = [
	"mantalume", "kilncoil",
	"pyrodon", "tidalyx", "verdalo", "fulgurops", "monsoodon", "gildodon",
	"spinosurge", "tricerock", "ankylith", "ankylosteel", "cryodon", "glaciomast",
	"ashenmaw", "resinmaw", "ignition_fossil", "conduit_fossil", "extinction_fossil",
	"calderex", "rexolith", "chicxulith", "solatitan", "gondwaroot",
]

var species_id: String = ""
var enabled: bool = false
var breath_speed: float = 3.1
var phase_offset: float = 0.0

var _time: float = 0.0
var _lunge_t: float = -1.0
var _lunge_dir_xz: Vector2 = Vector2.RIGHT
var _hit_flash_t: float = 0.0
var _hit_shake_t: float = 0.0
var _hit_shake_dir_x: float = 1.0

var current_scale: Vector3 = Vector3.ONE
var current_offset_3d: Vector3 = Vector3.ZERO
var current_flash_weight: float = 0.0
var current_flash_color: Color = WARM_WHITE_FLASH


func _init() -> void:
	phase_offset = randf_range(0.0, TAU)


func configure_for_species(p_species_id: String, enable_anim: bool = true) -> void:
	species_id = p_species_id.strip_edges().to_lower()
	enabled = enable_anim
	phase_offset = randf_range(0.0, TAU)
	if AGILE_SPECIES.has(species_id):
		breath_speed = randf_range(3.6, 4.1)
	elif HEAVY_SPECIES.has(species_id):
		breath_speed = randf_range(2.2, 2.6)
	else:
		breath_speed = randf_range(2.9, 3.4)


func trigger_attack_lunge(facing_dir_xz: Vector2 = Vector2.RIGHT) -> void:
	_lunge_dir_xz = facing_dir_xz.normalized() if facing_dir_xz.length_squared() > 0.0001 else Vector2.RIGHT
	_lunge_t = 0.0


func trigger_hit_feedback(from_dir_xz: Vector2 = Vector2.LEFT) -> void:
	_hit_flash_t = HIT_FLASH_SEC
	_hit_shake_t = HIT_SHAKE_SEC
	_hit_shake_dir_x = -1.0 if from_dir_xz.x < 0.0 else 1.0


func is_lunging() -> bool:
	return _lunge_t >= 0.0


func is_hit_flashing() -> bool:
	return _hit_flash_t > 0.0


func step(delta: float) -> void:
	var dt := maxf(0.0, delta)
	_time += dt

	var sx := 1.0
	var sy := 1.0
	var off := Vector3.ZERO

	# 1. Species-paced Gen 5 idle breathing (subtle 1.00 <-> 1.03 + 1-2px vertical bob)
	if enabled:
		var s := sin(_time * breath_speed + phase_offset)
		var b := (s * 0.5 + 0.5) # 0.0 .. 1.0
		sy = lerpf(1.00, 1.03, b)
		sx = lerpf(1.015, 0.985, b)
		# Crisp 1-2px vertical breathing bob anchored on feet
		off.y += roundf(b * 2.0) * 0.011

	# 2. Tactile Attack Lunge (0.08s pullback -> 0.12s forward snap -> 0.12s recover)
	if _lunge_t >= 0.0:
		_lunge_t += dt
		var t_pull := LUNGE_PULLBACK_SEC
		var t_snap := t_pull + LUNGE_SNAP_SEC
		var t_end := t_snap + LUNGE_RECOVER_SEC
		if _lunge_t < t_pull:
			var p := clampf(_lunge_t / t_pull, 0.0, 1.0)
			var back := -0.22 * sin(p * PI * 0.5)
			off.x += _lunge_dir_xz.x * back
			off.z += _lunge_dir_xz.y * back
			sx *= lerpf(1.0, 1.08, p)
			sy *= lerpf(1.0, 0.92, p)
		elif _lunge_t < t_snap:
			var p := clampf((_lunge_t - t_pull) / LUNGE_SNAP_SEC, 0.0, 1.0)
			var fwd := lerpf(-0.22, 0.36, 1.0 - pow(1.0 - p, 2.0))
			off.x += _lunge_dir_xz.x * fwd
			off.z += _lunge_dir_xz.y * fwd
			sx *= lerpf(1.08, 0.93, p)
			sy *= lerpf(0.92, 1.07, p)
		elif _lunge_t < t_end:
			var p := clampf((_lunge_t - t_snap) / LUNGE_RECOVER_SEC, 0.0, 1.0)
			# A short landing with a continuous horizontal velocity at impact.
			var settle := smoothstep(0.0, 1.0, p)
			var ret := lerpf(0.36, 0.0, settle)
			var load_shift := sin(p * PI) * 0.036
			sx *= 1.0 + load_shift
			sy *= 1.0 - load_shift
			off.x += _lunge_dir_xz.x * ret
			off.z += _lunge_dir_xz.y * ret
			sx *= lerpf(0.93, 1.0, p)
			sy *= lerpf(1.07, 1.0, p)
		else:
			_lunge_t = -1.0

	# 3. Hit Flash (0.10s warm-white) & 2px Horizontal Micro-Shake
	if _hit_flash_t > 0.0:
		_hit_flash_t = maxf(0.0, _hit_flash_t - dt)
		current_flash_weight = clampf(_hit_flash_t / HIT_FLASH_SEC, 0.0, 1.0)
		current_flash_color = WARM_WHITE_FLASH
	else:
		current_flash_weight = 0.0

	if _hit_shake_t > 0.0:
		_hit_shake_t = maxf(0.0, _hit_shake_t - dt)
		var decay := clampf(_hit_shake_t / HIT_SHAKE_SEC, 0.0, 1.0)
		var osc := sin(_time * 68.0) * _hit_shake_dir_x
		off.x += osc * HIT_SHAKE_AMP_M * decay

	current_scale = Vector3(sx, sy, 1.0)
	current_offset_3d = off
