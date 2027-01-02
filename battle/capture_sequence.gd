class_name CaptureSequence
extends CanvasLayer

## Iconic Pokémon-Style Canonical Capture Sequence (res://battle/capture_sequence.gd).
## - Uses all 23 official PokeAPI TEXTURE_FILTER_NEAREST sprites via PokeBallDatabase
##   (Poké, Great, Ultra, Master, Premier, Quick, Dusk, Timer, Net, Dive, Nest, Repeat,
##    Luxury, Heal, Dream, Beast, Heavy, Fast, Level, Lure, Moon, Friend, Love).
## - Color-matched parabolic throw trail + spinning actual ball sprite -> impact flash ->
##   ball-colored absorption beam pulling & shrinking the wild creature completely inside the
##   ball (emitting creature_absorbed so the arena target hides 100% during shakes & "Gotcha!").
## - 1-3 physics-weighted ball shakes with dust puffs, crisp lock-in click + ball-specific
##   signature catch burst VFX (golden sparkles for Luxury, dark-purple wisps for Dusk,
##   water droplets for Dive, teal web flash for Net, pink hearts for Love, purple-gold
##   rings for Master, etc.), and catch fanfare (-10 dB BGM duck).
## - Carved-basalt narration banner cleanly anchored ABOVE CaptureOrbQuickBar.

signal sequence_finished(caught: bool, wobbles: int)
signal wobble_performed(wobble_index: int)
signal creature_absorbed
signal creature_escaped
signal capture_succeeded
signal camera_push_changed(active: bool)
signal capture_impact_hit(strength: float)

@export var fast_mode: bool = false
@export var auto_start: bool = true

var _orb_id: String = "poke_ball"
var _target_species_id: String = ""
var _target_display_name: String = ""
var _target_tex: Texture2D = null
var _target_is_shiny: bool = false
var _start_px: Vector2 = Vector2(72.0, 174.0)
var _impact_px: Vector2 = Vector2(262.0, 126.0)
var _wobble_count: int = 3
var _will_catch: bool = true
var _is_critical_capture: bool = false
var _crit_air_stalled: bool = false
var _vfx_profile: Dictionary = {}

var _stage: _CaptureStageCanvas = null
var _glow_canvas: _CaptureGlowCanvas = null
var _stars_canvas: _CaptureStarsCanvas = null
var _phase: String = "idle" # "arc" | "crit_air" | "absorb" | "drop" | "wobble" | "caught" | "escaped"
var _phase_t: float = 0.0
var _orb_pos: Vector2 = Vector2.ZERO
var _shadow_ground_y: float = 144.0
var _orb_rot: float = 0.0
var _orb_scale: float = 1.0
var _orb_scale_vec: Vector2 = Vector2.ONE
var _ball_open_flash: float = 0.0
var _lock_click_flash: float = 0.0
var _absorb_scale: float = 1.0
var _beam_alpha: float = 0.0
var _flash_alpha: float = 0.0
var _flash_col_override: Color = Color(0, 0, 0, 0)
var _vignette_alpha: float = 0.16
var _vignette_target: float = 0.16
var _crit_glint_alpha: float = 0.0
var _crit_glint_pos: Vector2 = Vector2.ZERO
var _escape_bounce_y: float = 0.0
var _wobbles_done: int = 0
var _particles: Array[Dictionary] = []
var _spiral_particles: Array[Dictionary] = []
var _lock_stars: Array[Dictionary] = []
var _lock_sparkle_motes: Array[Dictionary] = []
var _trail_points: Array[Dictionary] = []
var _burst_rings: Array[Dictionary] = []
var _ground_rings: Array[Dictionary] = []
var _status_center: CenterContainer = null
var _status_panel: PanelContainer = null
var _status_label: Label = null
var _completed: bool = false
var _showcase_frozen: bool = false
var _enemy_hidden_emitted: bool = false
var _camera_pushed: bool = false

static var _smooth_star5_tex: ImageTexture = null
static var _soft_glow_halo_tex: ImageTexture = null
static var _twinkle_mote_tex: ImageTexture = null


func configure(
	orb_id: String,
	species_id: String,
	will_catch: bool,
	wobbles: int = 3,
	start_pos: Vector2 = Vector2(72.0, 174.0),
	impact_pos: Vector2 = Vector2(262.0, 126.0),
	is_shiny: bool = false,
	p_fast_mode: bool = false,
	is_critical_capture: bool = false,
	target_display_name: String = ""
) -> void:
	_orb_id = PokeBallDatabase.normalize_ball_id(orb_id)
	_target_species_id = species_id.strip_edges().to_lower()
	_target_display_name = target_display_name.strip_edges()
	if _target_display_name.is_empty():
		_target_display_name = GameState.get_species_default_display_name({"species_id": _target_species_id})
	_will_catch = will_catch
	_is_critical_capture = is_critical_capture
	_wobble_count = 1 if is_critical_capture else clampi(wobbles, 1, 3)
	_start_px = start_pos
	_impact_px = impact_pos
	_target_is_shiny = is_shiny
	fast_mode = p_fast_mode
	_vfx_profile = PokeBallDatabase.get_vfx_profile(_orb_id)
	_target_tex = BW2SpriteAtlas.get_species_texture(_target_species_id)


func get_wobbles_done() -> int:
	return _wobbles_done


func get_phase() -> String:
	return _phase


func did_trigger_critical_air_stall() -> bool:
	return _crit_air_stalled


func is_critical_capture() -> bool:
	return _is_critical_capture


func get_lock_star_count() -> int:
	return _lock_stars.size()


func get_lock_mote_count() -> int:
	return _lock_sparkle_motes.size()


func get_lock_star_states() -> Array[Dictionary]:
	return _lock_stars.duplicate(true)


static func get_smooth_star5_texture() -> ImageTexture:
	## Cached 64x64 smooth, classic Pokémon 5-pointed gold/yellow catch star:
	## softly curved/tapered points, bright white-cream core (#FFFBE6) blending seamlessly into
	## warm gold (#FFD24D) and amber (#F4A236), with ZERO harsh black outline.
	if _smooth_star5_tex != null:
		return _smooth_star5_tex
	const SZ := 64
	const HALF := 31.5
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# Folded 36-degree wedge curve from outer inset tip A (angle 0) to inner inset valley B (angle PI/5)
	var r_tip_base := 21.8
	var r_in_base := 8.1
	var round_r := 2.65
	var a_tip := Vector2(0.0, r_tip_base)
	var v_ang := PI / 5.0
	var b_val := Vector2(sin(v_ang) * r_in_base, cos(v_ang) * r_in_base)
	var chord := b_val - a_tip
	var n_out := Vector2(-chord.y, chord.x).normalized()
	# Slight inward quadratic curve gives smooth, tapered classic Pokémon star flanks
	var c_ctrl := a_tip.lerp(b_val, 0.54) - n_out * 1.25

	const SEGS := 16
	var pts: Array[Vector2] = []
	var angs: Array[float] = []
	for si in range(SEGS + 1):
		var t := float(si) / float(SEGS)
		var omt := 1.0 - t
		var pt := a_tip * (omt * omt) + c_ctrl * (2.0 * omt * t) + b_val * (t * t)
		pts.append(pt)
		angs.append(atan2(pt.x, pt.y))

	var c_core := Color("#FFFBE6")
	var c_gold := Color("#FFD24D")
	var c_amber := Color("#F4A236")
	var sector := TAU / 5.0

	for y in range(SZ):
		for x in range(SZ):
			var px := float(x) - HALF
			var py := float(y) - HALF
			var q := Vector2(px, -py) # +Y straight up so top point faces up
			var r := q.length()
			if r > 29.5:
				continue

			var a := atan2(q.x, q.y)
			a = fposmod(a + sector * 0.5, sector) - sector * 0.5
			a = absf(a)
			var w := Vector2(sin(a) * r, cos(a) * r)

			var min_d2 := 1e9
			for si in range(SEGS):
				var p0: Vector2 = pts[si]
				var p1: Vector2 = pts[si + 1]
				var seg := p1 - p0
				var l2 := seg.length_squared()
				var proj := clampf((w - p0).dot(seg) / maxf(0.0001, l2), 0.0, 1.0)
				var d2 := (w - (p0 + seg * proj)).length_squared()
				if d2 < min_d2:
					min_d2 = d2
			var min_d := sqrt(min_d2)

			# Exact ray-segment inside/outside check at angle a
			var r_bound := r_in_base
			var dir := Vector2(sin(a), cos(a))
			for si in range(SEGS):
				if a <= angs[si + 1] or si == SEGS - 1:
					var p0: Vector2 = pts[si]
					var seg: Vector2 = pts[si + 1] - p0
					var denom := dir.x * seg.y - dir.y * seg.x
					if absf(denom) > 0.00001:
						r_bound = (p0.x * seg.y - p0.y * seg.x) / denom
					break

			var raw_sd := min_d if (r > r_bound) else -min_d
			var sd := raw_sd - round_r
			var alpha := clampf((0.80 - sd) / 1.60, 0.0, 1.0)
			if alpha <= 0.002:
				continue

			var rad_n := clampf(r / 24.4, 0.0, 1.0)
			var depth_n := clampf(-sd / 10.2, 0.0, 1.0)
			var edge_blend := smoothstep(0.0, 0.44, depth_n) * (1.0 - smoothstep(0.54, 0.98, rad_n) * 0.54)
			var col := c_amber.lerp(c_gold, clampf(edge_blend * 1.18, 0.0, 1.0))
			var core_blend := smoothstep(0.24, 0.88, (1.0 - rad_n * 1.22) * 0.74 + depth_n * 0.42)
			col = col.lerp(c_core, core_blend)
			# Subtle sunlit upper-left sheen for luminous Pokémon star depth
			var sheen := clampf((-px * 0.42 - py * 0.88) / 26.0, 0.0, 1.0) * depth_n * 0.26
			col = col.lerp(Color(1.0, 1.0, 0.98), sheen)
			col.a = alpha
			img.set_pixel(x, y, col)

	_smooth_star5_tex = ImageTexture.create_from_image(img)
	return _smooth_star5_tex


static func get_soft_glow_halo_texture() -> ImageTexture:
	## Cached 64x64 radial additive glow halo (#FFFBE6 -> #FFD24D -> #F4A236 -> transparent).
	if _soft_glow_halo_tex != null:
		return _soft_glow_halo_tex
	const SZ := 64
	const HALF := 31.5
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	var c_core := Color("#FFFBE6")
	var c_gold := Color("#FFD24D")
	var c_amber := Color("#F4A236")
	for y in range(SZ):
		for x in range(SZ):
			var d := Vector2(float(x) - HALF, float(y) - HALF).length() / 30.5
			if d >= 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var g := pow(1.0 - d, 2.35)
			var col := c_core.lerp(c_gold, clampf(d * 1.65, 0.0, 1.0))
			col = col.lerp(c_amber, smoothstep(0.38, 0.95, d))
			col.a = g
			img.set_pixel(x, y, col)
	_soft_glow_halo_tex = ImageTexture.create_from_image(img)
	return _soft_glow_halo_tex


static func get_twinkle_mote_texture() -> ImageTexture:
	## Cached 9x9 crisp pixel-art 4-point sparkle mote (tapered arms, cream core, zero dark outline).
	if _twinkle_mote_tex != null:
		return _twinkle_mote_tex
	const SZ := 9
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c_w := Color("#FFFBE6")
	var c_c := Color(1.0, 0.95, 0.78, 0.96)
	var c_g := Color(1.0, 0.824, 0.302, 0.90)
	var c_t := Color(0.957, 0.635, 0.212, 0.68)
	var c_d := Color(1.0, 0.85, 0.42, 0.52)
	# Center diamond + tapered cardinal arms
	img.set_pixel(4, 4, c_w)
	for off in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		img.set_pixel(4 + off.x, 4 + off.y, c_w)
	for off in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		img.set_pixel(4 + off.x, 4 + off.y, c_c)
	for off in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
		img.set_pixel(4 + off.x, 4 + off.y, c_g)
	for off in [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(0, -4)]:
		img.set_pixel(4 + off.x, 4 + off.y, c_t)
	for diag in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		img.set_pixel(4 + diag.x, 4 + diag.y, c_d)
	_twinkle_mote_tex = ImageTexture.create_from_image(img)
	return _twinkle_mote_tex


func _exit_tree() -> void:
	_set_camera_push(false)


func _set_camera_push(active: bool) -> void:
	if _camera_pushed == active:
		return
	_camera_pushed = active
	camera_push_changed.emit(active)


static func get_ball_display_name(orb_id: String) -> String:
	return PokeBallDatabase.get_display_name(orb_id)


static func get_canonical_ball_texture(orb_id: String, locked_dark: bool = false, glow_button: bool = false) -> ImageTexture:
	return PokeBallDatabase.get_ball_texture(orb_id, locked_dark, glow_button)


static func get_canonical_ball_mini_icon(orb_id: String) -> ImageTexture:
	return PokeBallDatabase.get_ball_icon(orb_id, 10, false)


static func compute_catch_roll(
	enemy: ArenaBattler,
	orb_id: String,
	is_stun_catch: bool = false,
	guaranteed: bool = false,
	battle_context: Dictionary = {},
	is_first_throw: bool = false,
	force_critical: bool = false
) -> Dictionary:
	var cid := PokeBallDatabase.normalize_ball_id(orb_id)
	if guaranteed or is_stun_catch or cid == "master_ball" or enemy == null:
		return {
			"caught": true,
			"wobbles": 1 if force_critical else 3,
			"is_critical_capture": force_critical,
			"catch_chance": 1.0,
			"orb_mult": 255.0 if cid == "master_ball" else 1.0,
			"ball_id": cid,
		}
	return CaptureSystem.compute_capture_outcome(
		enemy.hp,
		enemy.max_hp,
		enemy.status,
		enemy.species_id,
		enemy.level,
		cid,
		battle_context,
		is_first_throw,
		false,
		force_critical
	)


static func build_ball_signature_particles(origin: Vector2, ball_id: String, count: int = 18) -> Dictionary:
	## Reusable particle + ring generator for both Catch Lock-In and Send-Out Release VFX!
	var vfx := PokeBallDatabase.get_vfx_profile(ball_id)
	var fx_kind: String = str(vfx.get("fx", "star"))
	var col_a: Color = vfx.get("burst_a", Color("#FFE05C")) as Color
	var col_b: Color = vfx.get("burst_b", Color("#FF6A58")) as Color
	var parts: Array[Dictionary] = []
	var rings: Array[Dictionary] = []

	# Signature expanding rings for special balls
	match fx_kind:
		"master_burst":
			rings.append({ "pos": origin, "rad": 4.0, "max_rad": 34.0, "col": col_a, "life": 0.55, "max_life": 0.55, "kind": "ring" })
			rings.append({ "pos": origin, "rad": 2.0, "max_rad": 24.0, "col": col_b, "life": 0.45, "max_life": 0.45, "kind": "ring" })
		"teal_web":
			rings.append({ "pos": origin, "rad": 6.0, "max_rad": 30.0, "col": col_a, "life": 0.52, "max_life": 0.52, "kind": "web" })
		"clock_ring", "ring_echo", "anvil_ring":
			rings.append({ "pos": origin, "rad": 4.0, "max_rad": 28.0, "col": col_a, "life": 0.50, "max_life": 0.50, "kind": fx_kind })
			rings.append({ "pos": origin, "rad": 2.0, "max_rad": 18.0, "col": col_b, "life": 0.40, "max_life": 0.40, "kind": "ring" })
		"beast_hex":
			rings.append({ "pos": origin, "rad": 5.0, "max_rad": 32.0, "col": col_a, "life": 0.56, "max_life": 0.56, "kind": "hex" })
			rings.append({ "pos": origin, "rad": 3.0, "max_rad": 22.0, "col": col_b, "life": 0.48, "max_life": 0.48, "kind": "hex" })
		"dark_wisp":
			rings.append({ "pos": origin, "rad": 5.0, "max_rad": 26.0, "col": col_a, "life": 0.54, "max_life": 0.54, "kind": "ring" })
		_:
			rings.append({ "pos": origin, "rad": 4.0, "max_rad": 22.0, "col": col_a, "life": 0.42, "max_life": 0.42, "kind": "ring" })

	for i in range(count):
		var ang := (TAU * float(i) / float(maxi(1, count))) + randf_range(-0.18, 0.18)
		var spd := randf_range(26.0, 74.0)
		var use_a := (i % 2 == 0)
		var pcol := (col_a if use_a else col_b).lightened(randf_range(0.0, 0.18))
		var vel := Vector2(cos(ang) * spd, sin(ang) * spd - 20.0)
		var grav := 58.0
		var shape := fx_kind
		if fx_kind in ["dark_wisp", "dream_mist", "pink_heart", "pastel_heal"]:
			vel = Vector2(cos(ang) * spd * 0.65, -randf_range(24.0, 56.0))
			grav = -12.0 if fx_kind != "dark_wisp" else -18.0
		elif fx_kind == "water_droplet":
			vel = Vector2(cos(ang) * spd * 0.85, sin(ang) * spd * 0.65 - 32.0)
			grav = 88.0
		elif fx_kind == "leaf":
			vel = Vector2(cos(ang) * spd * 0.75, -randf_range(16.0, 42.0))
			grav = 22.0
		elif fx_kind == "gold_sparkle":
			vel = Vector2(cos(ang) * spd * 0.95, sin(ang) * spd * 0.78 - 22.0)
			grav = 20.0
		elif fx_kind == "bolt":
			vel = Vector2(cos(ang) * spd * 1.15, sin(ang) * spd * 0.95 - 12.0)
			grav = 14.0

		parts.append({
			"pos": origin + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0)),
			"vel": vel,
			"col": pcol,
			"col2": col_b if use_a else col_a,
			"size": randf_range(2.4, 4.4),
			"life": randf_range(0.42, 0.72),
			"max_life": 0.72,
			"gravity": grav,
			"shape": shape,
			"seed": float(i) * 1.7,
		})

	return { "particles": parts, "rings": rings }


static func draw_ball_fx_ring(canvas: CanvasItem, ring: Dictionary) -> void:
	var life_r: float = clampf(float(ring["life"]) / maxf(0.01, float(ring["max_life"])), 0.0, 1.0)
	var u: float = 1.0 - life_r
	var rad: float = lerpf(float(ring["rad"]), float(ring["max_rad"]), ease(u, 0.45))
	var pos: Vector2 = ring["pos"] as Vector2
	var col: Color = ring["col"] as Color
	col.a *= life_r * 0.85
	var kind: String = str(ring.get("kind", "ring"))

	match kind:
		"web":
			# Teal net lattice burst (Net Ball!)
			canvas.draw_arc(pos, rad, 0.0, TAU, 16, col, 1.2, false)
			canvas.draw_arc(pos, rad * 0.56, 0.0, TAU, 12, Color(col.r, col.g, col.b, col.a * 0.75), 1.0, false)
			for wi in range(8):
				var wa := float(wi) * TAU / 8.0
				canvas.draw_line(pos, pos + Vector2(cos(wa) * rad, sin(wa) * rad), Color(col.r, col.g, col.b, col.a * 0.80), 1.0)
		"hex":
			# Electric cobalt/gold hexagon burst (Beast Ball!)
			var pts := PackedVector2Array()
			for hi in range(7):
				var ha := float(hi) * TAU / 6.0 + u * 0.65
				pts.append(pos + Vector2(cos(ha) * rad, sin(ha) * rad))
			canvas.draw_polyline(pts, col, 1.3)
		"clock_ring":
			canvas.draw_arc(pos, rad, 0.0, TAU, 24, col, 1.2, false)
			for ci in range(4):
				var ca := float(ci) * PI * 0.5 + u * 2.4
				canvas.draw_line(pos + Vector2(cos(ca) * (rad - 3.0), sin(ca) * (rad - 3.0)), pos + Vector2(cos(ca) * (rad + 2.0), sin(ca) * (rad + 2.0)), col, 1.1)
		_:
			canvas.draw_arc(pos, rad, 0.0, TAU, 24, col, 1.3, false)


static func draw_ball_fx_particle(canvas: CanvasItem, p: Dictionary) -> void:
	var pos: Vector2 = p["pos"] as Vector2
	var col: Color = p["col"] as Color
	var life_r: float = clampf(float(p["life"]) / maxf(0.01, float(p["max_life"])), 0.0, 1.0)
	col.a *= life_r
	var ps: float = float(p["size"]) * lerpf(0.45, 1.15, life_r)
	var shape: String = str(p.get("shape", "star"))

	match shape:
		"dust":
			canvas.draw_circle(pos, ps * 0.65, col)
		"smoke":
			canvas.draw_circle(pos, ps * 1.05, Color(col.r, col.g, col.b, col.a * 0.58))
			canvas.draw_circle(pos + Vector2(-ps * 0.25, -ps * 0.2), ps * 0.58, Color(1.0, 0.98, 0.92, col.a * 0.72))
		"sweat_spark":
			var vel_s: Vector2 = p.get("vel", Vector2(1.0, -1.0)) as Vector2
			var dir_s := vel_s.normalized() if vel_s.length_squared() > 0.01 else Vector2(0.7, -0.7)
			canvas.draw_line(pos - dir_s * (ps * 1.15), pos + dir_s * (ps * 1.15), col, 1.5)
			canvas.draw_rect(Rect2(pos - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color(1.0, 0.98, 0.88, col.a))
		"gold_star":
			# Smooth classic Pokémon 5-pointed gold/yellow star (zero harsh black outline!)
			var star_tex := get_smooth_star5_texture()
			var dsz: float = maxf(6.0, ps * 2.4)
			var rot_s: float = float(p.get("rot", 0.0))
			canvas.draw_set_transform(pos, rot_s, Vector2.ONE)
			canvas.draw_texture_rect(star_tex, Rect2(-dsz * 0.5, -dsz * 0.5, dsz, dsz), false, Color(1.0, 1.0, 1.0, col.a))
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"pink_heart":
			# Crisp pixel heart (Love Ball!)
			var s := maxf(1.2, ps * 0.42)
			canvas.draw_rect(Rect2(pos + Vector2(-s * 1.4, -s), Vector2(s * 1.2, s * 1.2)), col)
			canvas.draw_rect(Rect2(pos + Vector2(s * 0.2, -s), Vector2(s * 1.2, s * 1.2)), col)
			canvas.draw_rect(Rect2(pos + Vector2(-s * 1.0, 0.0), Vector2(s * 2.0, s * 1.1)), col)
			canvas.draw_rect(Rect2(pos + Vector2(-s * 0.4, s * 0.9), Vector2(s * 0.8, s * 0.8)), col)
			canvas.draw_rect(Rect2(pos + Vector2(-s * 0.9, -s * 0.6), Vector2(s * 0.6, s * 0.6)), Color(1.0, 0.96, 0.98, col.a))
		"dark_wisp":
			# Eerie dark-purple rising shadow wisp (Dusk Ball!)
			canvas.draw_circle(pos, ps * 0.85, Color(0.16, 0.06, 0.24, col.a * 0.88))
			canvas.draw_circle(pos + Vector2(0.0, -ps * 0.35), ps * 0.55, col)
			canvas.draw_rect(Rect2(pos - Vector2(0.8, ps * 0.6), Vector2(1.6, 1.6)), Color(0.88, 0.72, 1.0, col.a))
		"water_droplet":
			# Crisp ocean droplet + white highlight (Dive / Lure Ball!)
			canvas.draw_circle(pos + Vector2(0.0, ps * 0.25), ps * 0.58, col)
			canvas.draw_line(pos + Vector2(0.0, -ps * 0.75), pos + Vector2(0.0, ps * 0.25), col, 1.5)
			canvas.draw_rect(Rect2(pos + Vector2(-0.8, 0.0), Vector2(1.2, 1.2)), Color(1.0, 1.0, 1.0, col.a * 0.9))
		"pastel_heal":
			# Soothing pixel '+' cross (Heal Ball!)
			canvas.draw_line(pos + Vector2(-ps, 0.0), pos + Vector2(ps, 0.0), col, 1.5)
			canvas.draw_line(pos + Vector2(0.0, -ps), pos + Vector2(0.0, ps), col, 1.5)
			canvas.draw_rect(Rect2(pos - Vector2(0.7, 0.7), Vector2(1.4, 1.4)), Color(1.0, 1.0, 1.0, col.a))
		"bolt":
			# Crackling zigzag bolt (Quick / Fast Ball!)
			var pts := PackedVector2Array([
				pos + Vector2(-ps * 0.6, -ps),
				pos + Vector2(ps * 0.3, -ps * 0.1),
				pos + Vector2(-ps * 0.3, ps * 0.1),
				pos + Vector2(ps * 0.6, ps),
			])
			canvas.draw_polyline(pts, col, 1.3)
		"leaf":
			# Fluttering emerald leaf (Nest / Friend Ball!)
			var pts := PackedVector2Array([
				pos + Vector2(-ps, 0.0),
				pos + Vector2(0.0, -ps * 0.6),
				pos + Vector2(ps, 0.0),
				pos + Vector2(0.0, ps * 0.6),
			])
			canvas.draw_colored_polygon(pts, col)
		"crescent":
			# Golden crescent moon (Moon Ball!)
			canvas.draw_arc(pos, ps * 0.75, -PI * 0.75, PI * 0.75, 10, col, 1.5, false)
		"dream_mist":
			canvas.draw_circle(pos, ps * 0.90, Color(col.r, col.g, col.b, col.a * 0.55))
			canvas.draw_circle(pos + Vector2(-ps * 0.3, -ps * 0.2), ps * 0.45, Color(1.0, 0.90, 0.98, col.a * 0.85))
		"beast_hex":
			var pts := PackedVector2Array([
				pos + Vector2(0.0, -ps),
				pos + Vector2(ps * 0.85, 0.0),
				pos + Vector2(0.0, ps),
				pos + Vector2(-ps * 0.85, 0.0),
			])
			canvas.draw_colored_polygon(pts, col)
		"gold_sparkle", "master_burst":
			var m_tex := get_twinkle_mote_texture()
			var msz := maxf(4.0, ps * 2.1)
			canvas.draw_texture_rect(m_tex, Rect2(pos - Vector2(msz * 0.5, msz * 0.5), Vector2(msz, msz)), false, Color(col.r, col.g, col.b, col.a))
		_:
			# Delicate tapered 4-point Pokémon pixel sparkle mote (no harsh geometric cross!)
			var sp_tex := get_twinkle_mote_texture()
			var ssz := maxf(4.0, ps * 1.9)
			canvas.draw_texture_rect(sp_tex, Rect2(pos - Vector2(ssz * 0.5, ssz * 0.5), Vector2(ssz, ssz)), false, Color(col.r, col.g, col.b, col.a))


func _ready() -> void:
	layer = 72
	process_mode = Node.PROCESS_MODE_ALWAYS
	_orb_pos = _start_px
	if _vfx_profile.is_empty():
		_vfx_profile = PokeBallDatabase.get_vfx_profile(_orb_id)

	var root := Control.new()
	root.name = "CaptureSequenceRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	_stage = _CaptureStageCanvas.new()
	_stage.owner_seq = self
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(_stage)

	# Soft additive glow halo layer for catch click-in flash, star halos & sparkle glints
	_glow_canvas = _CaptureGlowCanvas.new()
	_glow_canvas.owner_seq = self
	_glow_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var glow_mat := CanvasItemMaterial.new()
	glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_canvas.material = glow_mat
	root.add_child(_glow_canvas)

	# Smooth classic Pokémon 5-pointed catch stars layer cleanly atop their additive halos
	_stars_canvas = _CaptureStarsCanvas.new()
	_stars_canvas.owner_seq = self
	_stars_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stars_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(_stars_canvas)

	# Carved-Basalt & Hammered-Bronze Narration Banner cleanly stacked ABOVE CaptureOrbQuickBar (1, 2, or 3 rows!)
	_status_center = CenterContainer.new()
	_status_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_status_center.offset_top = -78
	_status_center.offset_bottom = -56
	_status_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_status_center)
	call_deferred("_sync_banner_above_orb_bar")

	_status_panel = PanelContainer.new()
	_status_panel.name = "CaptureStatusBanner"
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.072, 0.082, 0.114, 0.96)
	sb.border_color = Color("#DFA842")
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(4)
	sb.anti_aliasing = false
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0.0, 2.0)
	_status_panel.add_theme_stylebox_override("panel", sb)
	_status_center.add_child(_status_panel)

	var banner_hb := HBoxContainer.new()
	banner_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_hb.add_theme_constant_override("separation", 5)
	_status_panel.add_child(banner_hb)

	var ball_ic := TextureRect.new()
	ball_ic.name = "BannerBallIcon"
	ball_ic.texture = get_canonical_ball_mini_icon(_orb_id)
	ball_ic.custom_minimum_size = Vector2(10.0, 10.0)
	ball_ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ball_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	banner_hb.add_child(ball_ic)

	_status_label = Label.new()
	_status_label.name = "CaptureStatusLabel"
	_status_label.text = "You threw a %s!" % get_ball_display_name(_orb_id)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f := BattleHUD.get_display_font()
	if f != null:
		_status_label.add_theme_font_override("font", f)
	_status_label.add_theme_font_size_override("font_size", 6)
	_status_label.add_theme_color_override("font_color", Color("#FFF3D4"))
	_status_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.92))
	_status_label.add_theme_constant_override("shadow_offset_x", 1)
	_status_label.add_theme_constant_override("shadow_offset_y", 1)
	banner_hb.add_child(_status_label)

	if auto_start and not _showcase_frozen:
		call_deferred("_run_sequence")


func _emit_creature_absorbed_once() -> void:
	if _enemy_hidden_emitted:
		return
	_enemy_hidden_emitted = true
	creature_absorbed.emit()


func _spawn_signature_burst(origin: Vector2, count: int = 20) -> void:
	var pack := build_ball_signature_particles(origin, _orb_id, count)
	for p in (pack["particles"] as Array):
		_particles.append(p)
	for r in (pack["rings"] as Array):
		_burst_rings.append(r)


func _run_sequence() -> void:
	if _showcase_frozen:
		return
	var ball_name := get_ball_display_name(_orb_id)
	var sp_name := _target_display_name
	var trail_col: Color = _vfx_profile.get("trail", Color("#FF5648")) as Color
	var rest_pos := Vector2(_impact_px.x, _impact_px.y + 18.0)
	_shadow_ground_y = _start_px.y + 8.0
	_orb_scale_vec = Vector2.ONE
	_vignette_target = 0.16

	if fast_mode:
		_phase = "arc"
		if AudioManager != null:
			AudioManager.play_catch_sfx("ball_throw")
		if _is_critical_capture:
			_crit_air_stalled = true
			if AudioManager != null:
				AudioManager.play_catch_sfx("ball_crit_air")
		if AudioManager != null:
			AudioManager.play_catch_sfx("ball_absorb")
			AudioManager.play_catch_sfx("ball_bounce", 1.0, 0.0)
		_emit_creature_absorbed_once()
		_orb_pos = rest_pos
		_shadow_ground_y = rest_pos.y + 8.5
		_absorb_scale = 0.0
		_beam_alpha = 0.0
		_set_camera_push(true)
		# Keep a brief real mid-flight window so encounter banners fade cleanly (0.20s)
		# and double-throw spam guards remain active while the Poké Ball is in flight!
		if is_inside_tree() and get_tree() != null:
			await get_tree().create_timer(0.30, true).timeout
		if not is_inside_tree() or is_queued_for_deletion():
			return
		for wi in range(_wobble_count):
			_wobbles_done = wi + 1
			if AudioManager != null:
				AudioManager.play_catch_sfx("ball_shake", 1.0 + 0.03 * float(wi), 0.0)
			wobble_performed.emit(_wobbles_done)
		_set_camera_push(false)
		_phase = "caught" if _will_catch else "escaped"
		if _will_catch:
			_spawn_lock_celebration_stars(rest_pos)
			if str(_vfx_profile.get("fx", "star")) != "star":
				_spawn_signature_burst(rest_pos + Vector2(0.0, -5.0), 12)
			if AudioManager != null:
				AudioManager.play_catch_sfx("ball_click")
				AudioManager.play_catch_fanfare()
		else:
			creature_escaped.emit()
			if AudioManager != null:
				AudioManager.play_catch_sfx("ball_break")
				AudioManager.play_cry(_target_species_id)
		_finish_sequence()
		return

	# ==========================================================================
	# 1. Parabolic Throw & Pixel Ribbon / Sparkle Trail (+ Gen 5 Critical Stall!)
	# ==========================================================================
	_phase = "arc"
	_trail_points.clear()
	_orb_scale_vec = Vector2.ONE
	if AudioManager != null:
		AudioManager.play_catch_sfx("ball_throw")

	var apex_u: float = 0.54
	var arc_dur_first: float = 0.24 if _is_critical_capture else 0.42
	await _animate_duration(arc_dur_first, func(u_raw: float) -> void:
		var u: float = u_raw * apex_u if _is_critical_capture else u_raw
		var lin := _start_px.lerp(_impact_px, u)
		var arc_h := sin(u * PI) * 62.0
		_orb_pos = Vector2(lin.x, lin.y - arc_h)
		_shadow_ground_y = lerpf(_start_px.y + 8.0, rest_pos.y + 8.5, u)
		_orb_rot = u * TAU * 2.8
		var sc := lerpf(0.86, 1.18, sin(u * PI))
		_orb_scale = sc
		_orb_scale_vec = Vector2(sc, sc)
		_trail_points.append({
			"pos": _orb_pos,
			"col": trail_col,
			"life": 0.26,
			"max_life": 0.26,
			"rad": lerpf(1.5, 3.6, sin(u * PI)),
		})
		if randf() < 0.55:
			_particles.append({
				"pos": _orb_pos + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0)),
				"vel": Vector2(randf_range(-12.0, 6.0), randf_range(-8.0, 12.0)),
				"col": Color("#FFF2B2") if (randi() % 2 == 0) else trail_col.lightened(0.32),
				"size": randf_range(1.6, 2.8),
				"life": 0.22,
				"max_life": 0.22,
				"gravity": 10.0,
				"shape": "star",
			})
	)

	# 1b. Gen 5 B2W2 Critical Capture Mid-Air Stall + Horizontal Pixel-Shudder + Silver/Amber Glint Ring!
	if _is_critical_capture:
		_phase = "crit_air"
		_crit_air_stalled = true
		var stall_pos := _orb_pos
		_crit_glint_pos = stall_pos
		_crit_glint_alpha = 1.0
		_flash_col_override = Color("#FFF4D2")
		_flash_alpha = 0.42
		if is_instance_valid(_status_label):
			_status_label.text = "CRITICAL CAPTURE!"
		# Silver + amber metallic mid-air glint rings & sharp glint sparks
		_burst_rings.append({ "pos": stall_pos, "rad": 4.0, "max_rad": 36.0, "col": Color("#EAF8FF"), "life": 0.42, "max_life": 0.42, "kind": "ring" })
		_burst_rings.append({ "pos": stall_pos, "rad": 2.0, "max_rad": 24.0, "col": Color("#F4B844"), "life": 0.34, "max_life": 0.34, "kind": "ring" })
		_spawn_starburst(stall_pos, Color("#EBF8FF"), 10)
		_spawn_starburst(stall_pos, Color("#F4A236"), 6)
		if AudioManager != null:
			AudioManager.play_catch_sfx("ball_crit_air")
		await _animate_duration(0.36, func(u: float) -> void:
			var decay := 1.0 - u * 0.45
			var shudder_x := sin(u * PI * 10.0) * 4.8 * decay
			_orb_pos = stall_pos + Vector2(shudder_x, 0.0)
			_orb_rot = sin(u * PI * 10.0) * 0.24 * decay
			_orb_scale_vec = Vector2(1.18 + absf(sin(u * PI * 10.0)) * 0.10, 1.12)
			_crit_glint_alpha = 1.0 - u
		)
		_crit_glint_alpha = 0.0
		# Snap briskly down the second half of the arc onto the target!
		_phase = "arc"
		await _animate_duration(0.18, func(u_rem: float) -> void:
			var u: float = lerpf(apex_u, 1.0, ease(u_rem, 1.6))
			var lin := _start_px.lerp(_impact_px, u)
			var arc_h := sin(u * PI) * 62.0
			_orb_pos = Vector2(lin.x, lin.y - arc_h)
			_shadow_ground_y = lerpf(_start_px.y + 8.0, rest_pos.y + 8.5, u)
			_orb_rot = u * TAU * 3.4
			_orb_scale = lerpf(1.18, 1.04, u_rem)
			_orb_scale_vec = Vector2(_orb_scale, _orb_scale)
			_trail_points.append({
				"pos": _orb_pos,
				"col": Color("#FFE694"),
				"life": 0.22,
				"max_life": 0.22,
				"rad": lerpf(3.2, 1.6, u_rem),
			})
	)

	# ==========================================================================
	# 2. Impact Hitstop (0.06s) + Ball Open Flash + Crimson/Amber Digitization Beam
	# ==========================================================================
	_phase = "absorb"
	var absorb_ball_pos := _impact_px + Vector2(0.0, -18.0)
	_orb_pos = absorb_ball_pos
	_shadow_ground_y = rest_pos.y + 8.5
	_orb_rot = 0.0
	_orb_scale = 1.14
	_orb_scale_vec = Vector2(1.18, 1.10)
	_ball_open_flash = 1.0
	_flash_col_override = Color("#FF6A38")
	_flash_alpha = 0.85
	_beam_alpha = 1.0
	_emit_creature_absorbed_once()
	capture_impact_hit.emit(0.16)
	_spawn_signature_burst(_impact_px, 12)
	_spawn_inward_spiral_particles(_impact_px, absorb_ball_pos, 22)
	if AudioManager != null:
		AudioManager.play_catch_sfx("ball_absorb")
	# Crisp 0.06s hitstop freeze-frame right as the ball flashes open!
	await _animate_duration(0.06, func(_u: float) -> void:
		_absorb_scale = 1.0
		_beam_alpha = 0.95
		_ball_open_flash = 1.0
	)
	await _animate_duration(0.40, func(u: float) -> void:
		_absorb_scale = maxf(0.0, 1.0 - ease(u, 0.55))
		_beam_alpha = sin(clampf(u * 1.05, 0.0, 1.0) * PI)
		_ball_open_flash = maxf(0.0, 1.0 - u * 1.15)
		var pulse := 1.0 + sin(u * PI) * 0.26
		_orb_scale = pulse
		_orb_scale_vec = Vector2(pulse, pulse)
		_step_spiral_particles(absorb_ball_pos, u)
	)
	_absorb_scale = 0.0
	_beam_alpha = 0.0
	_ball_open_flash = 0.0
	_spiral_particles.clear()
	_orb_scale = 1.0
	_orb_scale_vec = Vector2.ONE

	# ==========================================================================
	# 3. Weighted Drop & 3 Dampening Squash-and-Stretch Bounces + Decaying Bounce SFX
	# ==========================================================================
	_phase = "drop"
	var drop_start_y := absorb_ball_pos.y
	# Initial fall to first ground contact
	await _animate_duration(0.18, func(u: float) -> void:
		var fall_u := u * u
		_orb_pos = Vector2(rest_pos.x, lerpf(drop_start_y, rest_pos.y, fall_u))
		_orb_scale_vec = Vector2(lerpf(1.0, 0.88, fall_u), lerpf(1.0, 1.14, fall_u))
	)
	# 3 Dampening bounces with squash-and-stretch, dust puffs & pitch/volume decay!
	var bounce_specs: Array[Dictionary] = [
		{ "dur": 0.20, "height": 22.0, "sq_x": 1.26, "sq_y": 0.75, "pitch": 1.00, "vol": 0.0, "dust": 7 },
		{ "dur": 0.15, "height": 10.0, "sq_x": 1.16, "sq_y": 0.84, "pitch": 1.09, "vol": -3.5, "dust": 5 },
		{ "dur": 0.11, "height": 4.0,  "sq_x": 1.08, "sq_y": 0.92, "pitch": 1.18, "vol": -7.0, "dust": 3 },
	]
	for bspec in bounce_specs:
		var sq_x: float = float(bspec["sq_x"])
		var sq_y: float = float(bspec["sq_y"])
		var bh: float = float(bspec["height"])
		_spawn_dust_puffs(rest_pos + Vector2(0.0, 7.0), int(bspec["dust"]))
		if AudioManager != null:
			AudioManager.play_catch_sfx("ball_bounce", float(bspec["pitch"]), float(bspec["vol"]))
		await _animate_duration(float(bspec["dur"]), func(u: float) -> void:
			if u < 0.22:
				var su := u / 0.22
				_orb_pos = rest_pos + Vector2(0.0, (1.0 - sq_y) * 5.0 * sin(su * PI))
				_orb_scale_vec = Vector2(lerpf(1.0, sq_x, sin(su * PI)), lerpf(1.0, sq_y, sin(su * PI)))
			else:
				var bu := (u - 0.22) / 0.78
				var arc_y := sin(bu * PI) * bh
				_orb_pos = Vector2(rest_pos.x, rest_pos.y - arc_y)
				var stretch := sin(bu * PI) * 0.10
				_orb_scale_vec = Vector2(1.0 - stretch * 0.7, 1.0 + stretch)
		)
	_orb_pos = rest_pos
	_orb_scale_vec = Vector2.ONE

	# ==========================================================================
	# 4. Suspense Shakes (Subtle Camera Push-In + Edge Vignette + 0.65s Beat Pause)
	# ==========================================================================
	_phase = "wobble"
	_vignette_target = 0.42
	_set_camera_push(true)
	await _animate_duration(0.26, func(_u: float) -> void: pass)

	for wi in range(_wobble_count):
		_wobbles_done = wi + 1
		if is_instance_valid(_status_label):
			if _is_critical_capture:
				_status_label.text = "Critical Capture — %s shook!" % ball_name
			else:
				_status_label.text = "%s shook%s" % [ball_name, ".".repeat(_wobbles_done)]
		wobble_performed.emit(_wobbles_done)
		var tilt_dir: float = -1.0 if (wi % 2 == 0) else 1.0
		_spawn_dust_puffs(rest_pos + Vector2(tilt_dir * 8.0, 6.5), 5)
		_spawn_sweat_sparks(rest_pos + Vector2(tilt_dir * 7.0, -5.0), tilt_dir, 4)
		if AudioManager != null:
			AudioManager.play_catch_sfx("ball_shake", 1.0 + 0.03 * float(wi), 0.0)
		await _animate_duration(0.38, func(u: float) -> void:
			# Crisp left-to-right counter-rock returning cleanly to upright center
			var sway: float = sin(u * PI * 2.0) * (1.0 - u * 0.48) if u > 0.55 else sin(u * PI / 0.55)
			var roll: float = tilt_dir * sway
			_orb_rot = roll * 0.52
			_orb_pos = rest_pos + Vector2(roll * 4.6, -absf(sway) * 1.8)
			_orb_scale_vec = Vector2(1.0 + absf(sway) * 0.07, 1.0 - absf(sway) * 0.05)
		)
		_orb_rot = 0.0
		_orb_pos = rest_pos
		_orb_scale_vec = Vector2.ONE
		# Authentic 0.65s suspense pause between shakes (shorter final pause before lock/break)
		var pause_sec: float = 0.65 if (wi < _wobble_count - 1) else 0.52
		await _animate_duration(pause_sec, func(_u: float) -> void: pass)

	# ==========================================================================
	# 5. Lock-In Celebration (Dimmed Ball + 5 Gold Stars + Ground Ring + Fanfare)
	#    OR Break-Free (White/Amber Flash + Smoke Ring + Bounce + Species Cry)
	# ==========================================================================
	_vignette_target = 0.14
	if _will_catch:
		_phase = "caught"
		_orb_rot = 0.0
		_orb_pos = rest_pos
		_orb_scale_vec = Vector2(1.10, 0.90)
		_flash_col_override = Color("#FFE484")
		_flash_alpha = 0.44
		_spawn_lock_celebration_stars(rest_pos)
		if str(_vfx_profile.get("fx", "star")) != "star":
			_spawn_signature_burst(rest_pos + Vector2(0.0, -5.0), 14)
		if is_instance_valid(_status_label):
			_status_label.text = "Gotcha! %s was caught!" % sp_name
		capture_succeeded.emit()
		if AudioManager != null:
			AudioManager.play_catch_sfx("ball_click")
		# Brief crisp click beat + settle squash before firing catch_fanfare.ogg (zero overlap!)
		await _animate_duration(0.24, func(u: float) -> void:
			_orb_scale_vec = Vector2(lerpf(1.10, 1.0, ease(u, 0.5)), lerpf(0.90, 1.0, ease(u, 0.5)))
		)
		_set_camera_push(false)
		var is_headless := DisplayServer.get_name() == "headless"
		var fanfare_wait_sec: float = 0.06 if is_headless else 3.60
		var fanfare_player: AudioStreamPlayer = null
		if AudioManager != null:
			fanfare_player = AudioManager.play_catch_fanfare()
			if fanfare_player != null and fanfare_player.stream != null and not is_headless:
				var stream_len: float = fanfare_player.stream.get_length()
				if stream_len > 0.5:
					fanfare_wait_sec = clampf(stream_len + 0.20, 2.80, 5.20)
		if is_headless:
			await _animate_duration(0.05, func(_u: float) -> void: pass)
		else:
			# Let the full Pokémon catch fanfare finish playing before opening the Paleodex / Nickname window!
			var waited: float = 0.0
			var min_hold: float = 2.60
			while waited < fanfare_wait_sec and is_inside_tree():
				await get_tree().process_frame
				var dt: float = get_process_delta_time()
				waited += dt
				var still_playing_fanfare := (
					AudioManager != null
					and AudioManager.is_jingle_playing
					and AudioManager.active_jingle_id in ["catch_fanfare", "catch_success"]
				)
				if waited >= min_hold and not still_playing_fanfare:
					break
			# Brief Pokémon-style breathing beat after the final fanfare note
			await _animate_duration(0.32, func(_u: float) -> void: pass)
	else:
		_phase = "escaped"
		_set_camera_push(false)
		_flash_col_override = Color("#FFF4D4")
		_flash_alpha = 0.85
		_absorb_scale = 0.35
		_escape_bounce_y = 0.0
		_spawn_escape_smoke_burst(rest_pos)
		if is_instance_valid(_status_label):
			_status_label.text = "Oh no! %s broke free!" % sp_name
		if AudioManager != null:
			AudioManager.play_catch_sfx("ball_break")
		await _animate_duration(0.48, func(u: float) -> void:
			# Elastic bounce re-materialization before handing control back to the 3D arena rig!
			var grow := ease(clampf(u * 1.35, 0.0, 1.0), 0.42)
			_absorb_scale = lerpf(0.32, 1.0, grow) + sin(u * PI) * 0.14
			_escape_bounce_y = -absf(sin(u * PI * 1.5)) * (1.0 - u * 0.65) * 16.0
		)
		_absorb_scale = 0.0
		creature_escaped.emit()
		if AudioManager != null and not _target_species_id.is_empty():
			AudioManager.play_cry(_target_species_id)
		await _animate_duration(0.18, func(_u: float) -> void: pass)

	_finish_sequence()


func set_showcase_pose(mode: String, pos: Vector2, status_text: String = "") -> void:
	## Deterministic showcase pose for visual inspection ("lock_burst" or "absorb_beam").
	_showcase_frozen = true
	_emit_creature_absorbed_once()
	_particles.clear()
	_spiral_particles.clear()
	_lock_stars.clear()
	_lock_sparkle_motes.clear()
	_lock_click_flash = 0.0
	_burst_rings.clear()
	_ground_rings.clear()
	_trail_points.clear()
	_orb_scale = 1.12
	_orb_scale_vec = Vector2(1.12, 1.12)
	_vignette_alpha = 0.28
	_vignette_target = 0.28

	if mode == "absorb_beam":
		_phase = "absorb"
		_impact_px = pos
		_orb_pos = pos + Vector2(0.0, -24.0)
		_shadow_ground_y = pos.y + 18.0
		_orb_rot = 0.0
		_absorb_scale = 0.68
		_beam_alpha = 0.96
		_ball_open_flash = 0.85
		_flash_alpha = 0.0
		_spawn_inward_spiral_particles(pos, _orb_pos, 22)
		_step_spiral_particles(_orb_pos, 0.42)
		var trail_col: Color = _vfx_profile.get("trail", Color("#FF5648")) as Color
		for ti in range(12):
			var u := float(ti) / 11.0
			var lin := _start_px.lerp(_orb_pos, u)
			var arc_h := sin(u * PI) * 54.0
			_trail_points.append({
				"pos": Vector2(lin.x, lin.y - arc_h),
				"col": trail_col,
				"life": 0.06 + u * 0.20,
				"max_life": 0.26,
				"rad": lerpf(1.2, 3.4, u),
			})
	else:
		_phase = "caught"
		_orb_pos = pos
		_shadow_ground_y = pos.y + 8.5
		_orb_rot = 0.0
		_orb_scale = 1.18
		_orb_scale_vec = Vector2(1.18, 1.18)
		_absorb_scale = 0.0
		_beam_alpha = 0.0
		_ball_open_flash = 0.0
		_flash_alpha = 0.0
		_spawn_lock_celebration_stars(pos)
		if str(_vfx_profile.get("fx", "star")) != "star":
			_spawn_signature_burst(pos + Vector2(0.0, -5.0), 10)
		_spawn_dust_puffs(pos + Vector2(0.0, 7.5), 4)
		# Advance real parabolic star & twinkling sparkle physics to the peak celebration frame!
		var sim_steps := 22
		var step_dt := 0.34 / float(sim_steps)
		for _si in range(sim_steps):
			_step_lock_celebration(step_dt)
		_lock_click_flash = 0.56
		var sim_dt := 0.24
		for p in _particles:
			var vel: Vector2 = p["vel"] as Vector2
			var grav: float = float(p.get("gravity", 60.0))
			p["pos"] = (p["pos"] as Vector2) + vel * sim_dt + Vector2(0.0, 0.5 * grav * sim_dt * sim_dt)
		for r in _burst_rings:
			r["life"] = float(r["max_life"]) * 0.52
		for gr in _ground_rings:
			gr["life"] = float(gr["max_life"]) * 0.54

	if is_instance_valid(_status_label) and not status_text.is_empty():
		_status_label.text = status_text
	if _phase == "caught":
		capture_succeeded.emit()
	_sync_banner_above_orb_bar()
	_redraw_all_canvases()


func set_showcase_wobble_pose(pos: Vector2, tilt: float = 0.24, status_text: String = "") -> void:
	set_showcase_pose("lock_burst", pos, status_text)
	_orb_rot = tilt
	_redraw_all_canvases()


func _redraw_all_canvases() -> void:
	if is_instance_valid(_stage):
		_stage.queue_redraw()
	if is_instance_valid(_glow_canvas):
		_glow_canvas.queue_redraw()
	if is_instance_valid(_stars_canvas):
		_stars_canvas.queue_redraw()


func _sync_banner_above_orb_bar() -> void:
	if not is_instance_valid(_status_center):
		return
	var top_off: float = -78.0
	var bot_off: float = -56.0
	var p := get_parent()
	if is_instance_valid(p):
		var orb_bar := p.find_child("CaptureOrbQuickBar", true, false) as Control
		if is_instance_valid(orb_bar) and orb_bar.visible:
			var orb_holder := orb_bar.get_parent() as Control
			if is_instance_valid(orb_holder):
				var bar_top := orb_holder.offset_top
				bot_off = minf(-56.0, bar_top - 4.0)
				top_off = bot_off - 22.0
	_status_center.offset_top = top_off
	_status_center.offset_bottom = bot_off


func _animate_duration(dur: float, step_cb: Callable) -> void:
	if _showcase_frozen:
		return
	var t := 0.0
	while t < dur and is_inside_tree() and not _showcase_frozen:
		var dt := get_process_delta_time()
		t = minf(dur, t + dt)
		step_cb.call(clampf(t / maxf(0.001, dur), 0.0, 1.0))
		_redraw_all_canvases()
		await get_tree().process_frame


func _finish_sequence() -> void:
	if _completed:
		return
	_completed = true
	_set_camera_push(false)
	sequence_finished.emit(_will_catch, _wobbles_done)


func _process(delta: float) -> void:
	if _showcase_frozen:
		_redraw_all_canvases()
		return
	_vignette_alpha = move_toward(_vignette_alpha, _vignette_target, delta * 1.4)
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.8)
	_step_lock_celebration(delta)
	for i in range(_trail_points.size() - 1, -1, -1):
		var tp: Dictionary = _trail_points[i]
		tp["life"] = float(tp["life"]) - delta
		if float(tp["life"]) <= 0.0:
			_trail_points.remove_at(i)
	for i in range(_burst_rings.size() - 1, -1, -1):
		var rg: Dictionary = _burst_rings[i]
		rg["life"] = float(rg["life"]) - delta
		if float(rg["life"]) <= 0.0:
			_burst_rings.remove_at(i)
	for i in range(_ground_rings.size() - 1, -1, -1):
		var gr: Dictionary = _ground_rings[i]
		gr["life"] = float(gr["life"]) - delta
		if float(gr["life"]) <= 0.0:
			_ground_rings.remove_at(i)
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_particles.remove_at(i)
			continue
		var pos: Vector2 = p["pos"] as Vector2
		var vel: Vector2 = p["vel"] as Vector2
		vel.y += float(p.get("gravity", 60.0)) * delta
		p["pos"] = pos + vel * delta
		p["vel"] = vel
	_redraw_all_canvases()


func _spawn_inward_spiral_particles(origin: Vector2, target: Vector2, count: int = 20) -> void:
	_spiral_particles.clear()
	for i in range(count):
		var ang0 := (TAU * float(i) / float(maxi(1, count))) + randf_range(-0.15, 0.15)
		var rad0 := randf_range(16.0, 34.0)
		var col := Color("#FF4638") if (i % 3 == 0) else (Color("#FFA832") if (i % 3 == 1) else Color("#FFF0A6"))
		_spiral_particles.append({
			"origin": origin + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 6.0)),
			"angle": ang0,
			"rad": rad0,
			"spin": randf_range(5.2, 7.6) * (1.0 if (i % 2 == 0) else -1.0),
			"pos": origin + Vector2(cos(ang0) * rad0, sin(ang0) * rad0 * 0.72),
			"col": col,
			"size": randf_range(1.8, 3.2),
		})


func _step_spiral_particles(target: Vector2, u: float) -> void:
	var pull := ease(u, 0.65)
	for sp in _spiral_particles:
		var orig: Vector2 = sp["origin"] as Vector2
		var center := orig.lerp(target, pull)
		var ang: float = float(sp["angle"]) + float(sp["spin"]) * u
		var r: float = float(sp["rad"]) * (1.0 - pull)
		sp["pos"] = center + Vector2(cos(ang) * r, sin(ang) * r * 0.65)


func _spawn_sweat_sparks(origin: Vector2, dir_x: float, count: int = 4) -> void:
	for i in range(count):
		var ang := (-PI * 0.5 + dir_x * randf_range(0.35, 1.05)) + float(i - 1) * 0.18
		var spd := randf_range(28.0, 52.0)
		_particles.append({
			"pos": origin,
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd),
			"col": Color("#FFF8D4") if (i % 2 == 0) else Color("#F4A236"),
			"size": randf_range(1.8, 2.8),
			"life": 0.24,
			"max_life": 0.24,
			"gravity": 42.0,
			"shape": "sweat_spark",
		})


func _spawn_lock_celebration_stars(rest_pos: Vector2) -> void:
	## Authentic B2W2 Catch Lock-In Celebration:
	##  - 5 staggered smooth 5-pointed Pokémon gold/yellow stars popping upward & outward in
	##    organic parabolic arcs from the top of the Poké Ball (with gentle spin, ease-out
	##    scale pop, soft additive glow halo, and smooth fade-out at/past the apex).
	##  - 6 tiny twinkling 4-point pixel sparkle motes around the Poké Ball's click-in flash.
	##  - Soft radial golden ground rings beneath the locked Poké Ball.
	_lock_stars.clear()
	_lock_sparkle_motes.clear()
	_lock_click_flash = 1.0

	var launch_top := rest_pos + Vector2(0.0, -6.5)
	var star_specs: Array[Dictionary] = [
		{ "delay": 0.00, "ox": -1.0, "vx": -14.0,  "vy": -142.0, "grav": 272.0, "rot0": -0.16, "rot_v": -1.35, "size": 14.0, "life": 0.86 },
		{ "delay": 0.035, "ox": 1.5, "vx": 58.0,   "vy": -132.0, "grav": 265.0, "rot0": 0.24,  "rot_v": 1.75,  "size": 12.6, "life": 0.82 },
		{ "delay": 0.065, "ox": -2.0, "vx": -82.0, "vy": -114.0, "grav": 252.0, "rot0": -0.32, "rot_v": -2.05, "size": 11.6, "life": 0.80 },
		{ "delay": 0.095, "ox": 2.2, "vx": 120.0,  "vy": -94.0,  "grav": 244.0, "rot0": 0.38,  "rot_v": 2.25,  "size": 10.2, "life": 0.76 },
		{ "delay": 0.120, "ox": -2.4, "vx": -134.0,"vy": -76.0,  "grav": 234.0, "rot0": -0.12, "rot_v": -1.85, "size": 9.4,  "life": 0.74 },
	]
	for spec in star_specs:
		var orig := launch_top + Vector2(float(spec["ox"]), 0.0)
		var delay_s: float = float(spec["delay"])
		_lock_stars.append({
			"origin": orig,
			"pos": orig,
			"vx": float(spec["vx"]),
			"vy": float(spec["vy"]),
			"gravity": float(spec["grav"]),
			"delay": delay_s,
			"age": -delay_s,
			"max_life": float(spec["life"]),
			"rot0": float(spec["rot0"]),
			"rot": float(spec["rot0"]),
			"rot_vel": float(spec["rot_v"]),
			"base_size": float(spec["size"]),
			"scale": 0.0,
			"alpha": 0.0,
		})

	# 6 tiny twinkling 4-point pixel sparkle motes orbiting/drifting around the click-in flash
	var mote_specs: Array[Dictionary] = [
		{ "ang": -2.72, "rad": 12.5, "spd": 16.0, "delay": 0.00, "size": 7.0, "phase": 0.4, "freq": 13.5, "life": 0.78, "tint": Color("#FFFBE6") },
		{ "ang": -0.42, "rad": 13.0, "spd": 18.0, "delay": 0.02, "size": 6.5, "phase": 1.6, "freq": 15.0, "life": 0.76, "tint": Color("#FFD24D") },
		{ "ang": -1.92, "rad": 11.0, "spd": 14.0, "delay": 0.04, "size": 5.5, "phase": 2.5, "freq": 12.0, "life": 0.72, "tint": Color("#FFFBE6") },
		{ "ang": -1.12, "rad": 11.5, "spd": 15.0, "delay": 0.05, "size": 6.0, "phase": 0.9, "freq": 14.5, "life": 0.74, "tint": Color("#FFD24D") },
		{ "ang": 2.78,  "rad": 13.5, "spd": 13.0, "delay": 0.07, "size": 5.5, "phase": 1.9, "freq": 16.0, "life": 0.68, "tint": Color("#F4A236") },
		{ "ang": 0.34,  "rad": 14.0, "spd": 14.0, "delay": 0.08, "size": 6.0, "phase": 0.2, "freq": 13.0, "life": 0.70, "tint": Color("#FFFBE6") },
	]
	for ms in mote_specs:
		var ang: float = float(ms["ang"])
		var rad: float = float(ms["rad"])
		var spd: float = float(ms["spd"])
		var m_orig := rest_pos + Vector2(cos(ang) * rad, -2.5 + sin(ang) * rad * 0.72)
		var m_delay: float = float(ms["delay"])
		_lock_sparkle_motes.append({
			"origin": m_orig,
			"pos": m_orig,
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd * 0.65 - 10.0),
			"delay": m_delay,
			"age": -m_delay,
			"max_life": float(ms["life"]),
			"base_size": float(ms["size"]),
			"twinkle_phase": float(ms["phase"]),
			"twinkle_freq": float(ms["freq"]),
			"tint": ms["tint"] as Color,
			"twinkle": 0.0,
			"alpha": 0.0,
		})

	# Soft expanding radial ground rings directly beneath the locked Pokéball!
	_ground_rings.append({
		"pos": rest_pos + Vector2(0.0, 8.5),
		"rx": 6.0,
		"max_rx": 34.0,
		"col": Color("#FFD85C"),
		"life": 0.68,
		"max_life": 0.68,
	})
	_ground_rings.append({
		"pos": rest_pos + Vector2(0.0, 8.5),
		"rx": 3.0,
		"max_rx": 22.0,
		"col": Color("#FFF6C4"),
		"life": 0.52,
		"max_life": 0.52,
	})


func _step_lock_celebration(delta: float) -> void:
	if _lock_click_flash > 0.0:
		_lock_click_flash = maxf(0.0, _lock_click_flash - delta * 1.95)

	for i in range(_lock_stars.size() - 1, -1, -1):
		var st: Dictionary = _lock_stars[i]
		var age: float = float(st["age"]) + delta
		st["age"] = age
		if age < 0.0:
			st["alpha"] = 0.0
			st["scale"] = 0.0
			continue
		var max_life: float = maxf(0.05, float(st["max_life"]))
		if age >= max_life:
			_lock_stars.remove_at(i)
			continue
		var u: float = clampf(age / max_life, 0.0, 1.0)
		var orig: Vector2 = st["origin"] as Vector2
		var vx: float = float(st["vx"])
		var vy: float = float(st["vy"])
		var g: float = float(st["gravity"])
		st["pos"] = orig + Vector2(vx * age, vy * age + 0.5 * g * age * age)
		st["rot"] = float(st["rot0"]) + float(st["rot_vel"]) * age * (1.0 - 0.35 * u)
		# Smooth ease-out scale pop -> gentle settle -> soft shrink near/past apex
		var sc: float
		if u < 0.16:
			var p_u := u / 0.16
			sc = lerpf(0.18, 1.15, 1.0 - pow(1.0 - p_u, 3.0))
		elif u < 0.34:
			var s_u := (u - 0.16) / 0.18
			sc = lerpf(1.15, 1.00, ease(s_u, 0.6))
		else:
			var t_u := (u - 0.34) / 0.66
			sc = lerpf(1.00, 0.72, t_u)
		st["scale"] = sc
		# Crisp fade-in, bright peak arc, gentle fade-out at/past the apex
		var a: float
		if u < 0.06:
			a = u / 0.06
		elif u < 0.54:
			a = 1.0
		else:
			var f_u := (u - 0.54) / 0.46
			a = pow(maxf(0.0, 1.0 - f_u), 1.45)
		st["alpha"] = a

	for i in range(_lock_sparkle_motes.size() - 1, -1, -1):
		var mt: Dictionary = _lock_sparkle_motes[i]
		var age: float = float(mt["age"]) + delta
		mt["age"] = age
		if age < 0.0:
			mt["alpha"] = 0.0
			continue
		var max_life: float = maxf(0.05, float(mt["max_life"]))
		if age >= max_life:
			_lock_sparkle_motes.remove_at(i)
			continue
		var u: float = clampf(age / max_life, 0.0, 1.0)
		var orig: Vector2 = mt["origin"] as Vector2
		var vel: Vector2 = mt["vel"] as Vector2
		# Gentle damped outward float around the click-in flash
		var drift_t := (1.0 - exp(-age * 3.2)) / 3.2
		mt["pos"] = orig + vel * drift_t
		var tw: float = 0.52 + 0.48 * absf(sin(age * float(mt["twinkle_freq"]) + float(mt["twinkle_phase"])))
		mt["twinkle"] = tw
		var env: float = clampf(u / 0.10, 0.0, 1.0) * (1.0 - smoothstep(0.55, 1.0, u))
		mt["alpha"] = env * (0.65 + 0.35 * tw)


func _spawn_escape_smoke_burst(rest_pos: Vector2) -> void:
	## Break-Free Escape VFX: bright white/amber flash + expanding smoke ring + puff clouds!
	_burst_rings.append({ "pos": rest_pos, "rad": 4.0, "max_rad": 38.0, "col": Color("#FFF4D4"), "life": 0.44, "max_life": 0.44, "kind": "ring" })
	_burst_rings.append({ "pos": rest_pos, "rad": 2.0, "max_rad": 26.0, "col": Color("#FFA43A"), "life": 0.36, "max_life": 0.36, "kind": "ring" })
	_ground_rings.append({ "pos": rest_pos + Vector2(0.0, 8.5), "rx": 6.0, "max_rx": 32.0, "col": Color("#FFF0C8"), "life": 0.42, "max_life": 0.42 })
	for i in range(14):
		var ang := TAU * float(i) / 14.0 + randf_range(-0.15, 0.15)
		var spd := randf_range(28.0, 68.0)
		_particles.append({
			"pos": rest_pos + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0)),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 14.0),
			"col": Color("#F6EFE2") if (i % 2 == 0) else Color("#FFD074"),
			"size": randf_range(3.2, 5.4),
			"life": randf_range(0.36, 0.56),
			"max_life": 0.56,
			"gravity": -10.0,
			"shape": "smoke",
		})


func _spawn_starburst(origin: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		var ang := (TAU * float(i) / float(maxi(1, count))) + randf_range(-0.18, 0.18)
		var spd := randf_range(34.0, 86.0)
		_particles.append({
			"pos": origin,
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 22.0),
			"col": col.lightened(randf_range(0.0, 0.25)),
			"size": randf_range(2.2, 4.0),
			"life": randf_range(0.38, 0.65),
			"max_life": 0.65,
			"gravity": 64.0,
			"shape": "star",
		})


func _spawn_dust_puffs(origin: Vector2, count: int) -> void:
	for i in range(count):
		_particles.append({
			"pos": origin + Vector2(randf_range(-5.0, 5.0), randf_range(-2.0, 2.0)),
			"vel": Vector2(randf_range(-22.0, 22.0), randf_range(-22.0, -8.0)),
			"col": Color(0.88, 0.82, 0.72, 0.86),
			"size": randf_range(2.0, 3.6),
			"life": randf_range(0.24, 0.40),
			"max_life": 0.40,
			"gravity": 18.0,
			"shape": "dust",
		})


class _CaptureStageCanvas extends Control:
	var owner_seq: CaptureSequence = null

	func _draw() -> void:
		if owner_seq == null:
			return
		var seq := owner_seq
		var vfx: Dictionary = seq._vfx_profile
		var beam_col: Color = vfx.get("beam", Color("#FF3B30")) as Color
		var burst_a: Color = vfx.get("burst_a", Color("#FFE05C")) as Color

		# 1. Soft multi-band edge vignette (deepens smoothly during suspense shakes!)
		var va := seq._vignette_alpha
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.06, va * 0.42))
		var edge_bands: Array[Array] = [[16.0, 0.28], [32.0, 0.16], [52.0, 0.08]]
		for eb in edge_bands:
			var bw: float = float(eb[0])
			var ba: float = float(eb[1]) * va
			var vc := Color(0.01, 0.015, 0.035, ba)
			draw_rect(Rect2(0.0, 0.0, size.x, bw), vc)
			draw_rect(Rect2(0.0, size.y - bw, size.x, bw), vc)
			draw_rect(Rect2(0.0, bw, bw, maxf(0.0, size.y - bw * 2.0)), vc)
			draw_rect(Rect2(size.x - bw, bw, bw, maxf(0.0, size.y - bw * 2.0)), vc)

		# 2. Color-matched pixel ribbon + sparkle throw arc trail behind spinning Poké Ball
		for ti in range(seq._trail_points.size()):
			var tp: Dictionary = seq._trail_points[ti]
			var lr: float = clampf(float(tp["life"]) / maxf(0.01, float(tp["max_life"])), 0.0, 1.0)
			var tc: Color = tp["col"] as Color
			var tpos: Vector2 = tp["pos"] as Vector2
			var rad: float = float(tp["rad"]) * lr
			draw_circle(tpos, rad + 1.4, Color(tc.r, tc.g, tc.b, lr * 0.28))
			draw_circle(tpos, rad, Color(tc.r, tc.g, tc.b, lr * 0.72))
			if ti > 0:
				var prev_p: Vector2 = seq._trail_points[ti - 1]["pos"] as Vector2
				draw_line(prev_p, tpos, Color(tc.r, tc.g, tc.b, lr * 0.62), maxf(1.2, rad * 0.92))
				draw_line(prev_p, tpos, Color(1.0, 0.96, 0.84, lr * 0.48), maxf(0.8, rad * 0.42))

		# 3. Soft expanding radial ground rings on arena floor (Lock-In / Escape)
		for gr in seq._ground_rings:
			var gr_lr: float = clampf(float(gr["life"]) / maxf(0.01, float(gr["max_life"])), 0.0, 1.0)
			var gr_u: float = 1.0 - gr_lr
			var rx: float = lerpf(float(gr["rx"]), float(gr["max_rx"]), ease(gr_u, 0.45))
			var ry: float = rx * 0.34
			var gp: Vector2 = gr["pos"] as Vector2
			var gc: Color = gr["col"] as Color
			gc.a *= gr_lr * 0.85
			var g_pts := PackedVector2Array()
			for gi in range(25):
				var ga := float(gi) * TAU / 24.0
				g_pts.append(Vector2(gp.x + cos(ga) * rx, gp.y + sin(ga) * ry))
			draw_polyline(g_pts, gc, 1.8)
			draw_colored_polygon(g_pts, Color(gc.r, gc.g, gc.b, gc.a * 0.14))

		# 4. Crimson/Amber Digitization Energy Beam + Inward-Spiraling Pixel Particles!
		if seq._beam_alpha > 0.02 and seq._phase == "absorb":
			var outer_c := Color(0.98, 0.24, 0.22, 0.46 * seq._beam_alpha).lerp(Color(beam_col.r, beam_col.g, beam_col.b, 0.46 * seq._beam_alpha), 0.35)
			var core_c := Color(1.0, 0.82, 0.34, 0.78 * seq._beam_alpha)
			var beam_pts := PackedVector2Array([
				seq._orb_pos + Vector2(-2.5, 2.0),
				seq._orb_pos + Vector2(2.5, 2.0),
				seq._impact_px + Vector2(28.0 * seq._absorb_scale + 5.0, 14.0),
				seq._impact_px + Vector2(-28.0 * seq._absorb_scale - 5.0, 14.0),
			])
			draw_colored_polygon(beam_pts, outer_c)
			var core_pts := PackedVector2Array([
				seq._orb_pos + Vector2(-1.2, 2.0),
				seq._orb_pos + Vector2(1.2, 2.0),
				seq._impact_px + Vector2(12.0 * seq._absorb_scale + 2.0, 11.0),
				seq._impact_px + Vector2(-12.0 * seq._absorb_scale - 2.0, 11.0),
			])
			draw_colored_polygon(core_pts, core_c)

		# 5. Shrinking bright crimson/amber digitized silhouette during absorption, OR elastic re-materialize on escape!
		if seq._absorb_scale > 0.02 and seq._target_tex != null and seq._phase in ["absorb", "escaped"]:
			var sz := Vector2(64.0, 64.0) * seq._absorb_scale
			var pull_p := seq._impact_px.lerp(seq._orb_pos, 1.0 - seq._absorb_scale) if seq._phase == "absorb" else (seq._impact_px + Vector2(0.0, seq._escape_bounce_y))
			var dst := Rect2(pull_p - sz * 0.5, sz)
			if seq._phase == "absorb":
				var digi_tint := Color(1.65, 0.36, 0.26, clampf(seq._absorb_scale * 1.45, 0.0, 1.0))
				draw_texture_rect(seq._target_tex, dst, false, digi_tint)
				var amber_glow := Color(1.0, 0.84, 0.38, clampf(seq._absorb_scale * 0.55, 0.0, 0.65))
				draw_texture_rect(seq._target_tex, Rect2(dst.position + Vector2(-1.0, -1.0), dst.size + Vector2(2.0, 2.0)), false, amber_glow)
			else:
				draw_texture_rect(seq._target_tex, dst, false, Color(1.0, 1.0, 1.0, clampf(seq._absorb_scale * 1.35, 0.0, 1.0)))

		# Inward-spiraling pixel particles streaming into the open Pokéball core!
		if seq._phase == "absorb":
			for sp in seq._spiral_particles:
				var sp_p: Vector2 = sp["pos"] as Vector2
				var sp_c: Color = sp["col"] as Color
				var sp_s: float = float(sp["size"])
				draw_rect(Rect2(sp_p - Vector2(sp_s * 0.5, sp_s * 0.5), Vector2(sp_s, sp_s)), sp_c)

		# 6. Expanding ball-signature rings & metallic Critical Capture glint rings
		for rg in seq._burst_rings:
			CaptureSequence.draw_ball_fx_ring(self, rg)

		# 7. Dynamic Ground Shadow Ellipse cleanly tracking the ball's floor projection!
		var sh_y: float = (seq._orb_pos.y + 8.5) if seq._phase in ["wobble", "caught"] else seq._shadow_ground_y
		var alt: float = maxf(0.0, sh_y - (seq._orb_pos.y + 8.5))
		var alt_f: float = clampf(1.0 - alt / 78.0, 0.25, 1.0)
		var sh_rx: float = lerpf(4.2, 9.6, alt_f) * seq._orb_scale_vec.x
		var sh_ry: float = sh_rx * 0.36
		var sh_pts := PackedVector2Array()
		for si in range(20):
			var sa := float(si) * TAU / 20.0
			sh_pts.append(Vector2(seq._orb_pos.x + cos(sa) * sh_rx, sh_y + sin(sa) * sh_ry))
		draw_colored_polygon(sh_pts, Color(0.02, 0.02, 0.04, lerpf(0.22, 0.52, alt_f)))

		# 8. Crisp 16x16 TEXTURE_FILTER_NEAREST Canonical Pokéball Sprite with Squash-and-Stretch & Lock Dimming!
		if seq._phase != "escaped":
			draw_set_transform(seq._orb_pos, seq._orb_rot, seq._orb_scale_vec)
			var is_locked := (seq._phase == "caught")
			var glow_btn := seq._phase in ["wobble", "absorb", "crit_air"]
			var ball_tex := CaptureSequence.get_canonical_ball_texture(seq._orb_id, is_locked, glow_btn)
			if ball_tex != null:
				var ball_mod := Color(0.76, 0.78, 0.84, 1.0) if is_locked else Color.WHITE
				draw_texture_rect(ball_tex, Rect2(-8.0, -8.0, 16.0, 16.0), false, ball_mod)
			# Bright open-ball impact flash core during hitstop / absorption
			if seq._ball_open_flash > 0.04:
				var fc := Color(1.0, 0.94, 0.78, seq._ball_open_flash * 0.88)
				draw_circle(Vector2.ZERO, 9.5 * seq._ball_open_flash, Color(1.0, 0.45, 0.28, seq._ball_open_flash * 0.42))
				draw_circle(Vector2.ZERO, 5.2 * seq._ball_open_flash, fc)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 9. Critical Capture Mid-Air Metallic Cross Glint Flare!
		if seq._crit_glint_alpha > 0.02:
			var gp2 := seq._crit_glint_pos
			var ga2 := seq._crit_glint_alpha
			var fl := 18.0 * (0.65 + 0.55 * ga2)
			draw_line(gp2 + Vector2(-fl, 0.0), gp2 + Vector2(fl, 0.0), Color(0.92, 0.98, 1.0, ga2 * 0.95), 2.0)
			draw_line(gp2 + Vector2(0.0, -fl * 0.78), gp2 + Vector2(0.0, fl * 0.78), Color(1.0, 0.84, 0.38, ga2 * 0.90), 1.8)
			draw_circle(gp2, 4.5 * ga2, Color(1.0, 1.0, 1.0, ga2 * 0.92))

		# 10. Crisp 4-Point Twinkling Pixel Sparkle Motes around the Lock-In Click Flash!
		var mote_tex := CaptureSequence.get_twinkle_mote_texture()
		for mt in seq._lock_sparkle_motes:
			var ma: float = float(mt.get("alpha", 0.0))
			if ma <= 0.02:
				continue
			var mp: Vector2 = mt["pos"] as Vector2
			var tw: float = float(mt.get("twinkle", 1.0))
			var msz: float = float(mt.get("base_size", 6.0)) * lerpf(0.68, 1.12, tw)
			var mtint: Color = mt.get("tint", Color("#FFFBE6")) as Color
			draw_texture_rect(
				mote_tex,
				Rect2(mp.round() - Vector2(msz * 0.5, msz * 0.5), Vector2(msz, msz)),
				false,
				Color(mtint.r, mtint.g, mtint.b, ma)
			)

		# 11. Sweat Sparks, Dust Puffs, Smoke & Ball-Specific Signature Particles!
		for p in seq._particles:
			CaptureSequence.draw_ball_fx_particle(self, p)

		if seq._flash_alpha > 0.02:
			var fc2 := seq._flash_col_override if seq._flash_col_override.a > 0.01 else burst_a
			draw_rect(Rect2(Vector2.ZERO, size), Color(fc2.r, fc2.g, fc2.b, seq._flash_alpha * 0.34))


class _CaptureGlowCanvas extends Control:
	var owner_seq: CaptureSequence = null

	func _draw() -> void:
		if owner_seq == null:
			return
		var seq := owner_seq
		var halo_tex := CaptureSequence.get_soft_glow_halo_texture()

		# 1. Soft warm golden click-in flash bloom centered on the locked Poké Ball
		if seq._phase == "caught" and seq._lock_click_flash > 0.02:
			var lf: float = seq._lock_click_flash
			var outer_sz: float = lerpf(34.0, 48.0, lf)
			draw_texture_rect(
				halo_tex,
				Rect2(seq._orb_pos - Vector2(outer_sz * 0.5, outer_sz * 0.5), Vector2(outer_sz, outer_sz)),
				false,
				Color(1.0, 0.80, 0.34, lf * 0.42)
			)
			var inner_sz: float = lerpf(16.0, 24.0, lf)
			draw_texture_rect(
				halo_tex,
				Rect2(seq._orb_pos - Vector2(inner_sz * 0.5, inner_sz * 0.5), Vector2(inner_sz, inner_sz)),
				false,
				Color(1.0, 0.97, 0.86, lf * 0.38)
			)

		# 2. Tiny soft warm additive glint behind each twinkling 4-point pixel sparkle mote
		for mt in seq._lock_sparkle_motes:
			var ma: float = float(mt.get("alpha", 0.0))
			if ma <= 0.02:
				continue
			var mp: Vector2 = mt["pos"] as Vector2
			var tw: float = float(mt.get("twinkle", 1.0))
			var gsz: float = float(mt.get("base_size", 6.0)) * lerpf(1.35, 2.05, tw)
			draw_texture_rect(
				halo_tex,
				Rect2(mp - Vector2(gsz * 0.5, gsz * 0.5), Vector2(gsz, gsz)),
				false,
				Color(1.0, 0.86, 0.44, ma * (0.28 + 0.24 * tw))
			)

		# 3. Soft additive golden/amber glow halo behind every smooth 5-pointed catch star!
		for st in seq._lock_stars:
			var sa: float = float(st.get("alpha", 0.0))
			var sc: float = float(st.get("scale", 0.0))
			if sa <= 0.02 or sc <= 0.02:
				continue
			var sp: Vector2 = st["pos"] as Vector2
			var star_sz: float = float(st.get("base_size", 12.0)) * sc
			var halo_outer: float = star_sz * 2.45
			draw_texture_rect(
				halo_tex,
				Rect2(sp - Vector2(halo_outer * 0.5, halo_outer * 0.5), Vector2(halo_outer, halo_outer)),
				false,
				Color(1.0, 0.78, 0.30, sa * 0.56)
			)
			var halo_core: float = star_sz * 1.45
			draw_texture_rect(
				halo_tex,
				Rect2(sp - Vector2(halo_core * 0.5, halo_core * 0.5), Vector2(halo_core, halo_core)),
				false,
				Color(1.0, 0.98, 0.88, sa * 0.42)
			)


class _CaptureStarsCanvas extends Control:
	var owner_seq: CaptureSequence = null

	func _draw() -> void:
		if owner_seq == null:
			return
		var seq := owner_seq
		var star_tex := CaptureSequence.get_smooth_star5_texture()
		for st in seq._lock_stars:
			var sa: float = float(st.get("alpha", 0.0))
			var sc: float = float(st.get("scale", 0.0))
			if sa <= 0.02 or sc <= 0.02:
				continue
			var sp: Vector2 = st["pos"] as Vector2
			var rot: float = float(st.get("rot", 0.0))
			var sz: float = float(st.get("base_size", 12.0)) * sc
			draw_set_transform(sp, rot, Vector2.ONE)
			draw_texture_rect(
				star_tex,
				Rect2(-sz * 0.5, -sz * 0.5, sz, sz),
				false,
				Color(1.0, 1.0, 1.0, sa)
			)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
