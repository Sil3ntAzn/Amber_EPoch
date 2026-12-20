class_name AnimatedBiomeProp
extends Node2D

## Reusable Animated Pixel-Art Biome Prop & Warm Lantern Halo (res://overworld/animated_biome_prop.gd).
## Strictly TEXTURE_FILTER_NEAREST, 100% non-blocking, pixel-snapped motion for all 12 Kindle Isles
## settlements + Route Rest Houses. Automatically mirrored into 3D HD-2D by HD2DOverworldStage!

@export_enum(
	"wind_wheel",
	"storm_glass_glint",
	"chimney_smoke",
	"hot_spring_steam",
	"shore_foam",
	"harbor_buoy",
	"harbor_boat",
	"swaying_fern",
	"marsh_fireflies",
	"canopy_spores",
	"campfire_embers",
	"warm_window_halo",
	"drying_herb_rack",
	"apricorn_ore_barrels",
	"fossil_crates",
	"market_crates",
	"garden_planter"
) var prop_kind: String = "swaying_fern"

@export var phase_offset: float = 0.0
@export var prop_scale: float = 1.0
@export var glow_color: Color = Color("#FFAE38")
@export var glow_radius_px: float = 28.0
@export var glow_strength: float = 0.24

var anim_time: float = 0.0
var _halo_node: Node2D = null
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = absi((prop_kind + name + str(int(position.x)) + str(int(position.y))).hash()) + 9001
	if is_equal_approx(phase_offset, 0.0):
		phase_offset = _rng.randf_range(0.0, TAU)

	match prop_kind:
		"shore_foam", "harbor_buoy", "harbor_boat":
			z_index = -3
		"warm_window_halo":
			z_index = 4
			_mount_additive_halo(glow_radius_px, glow_color, glow_strength)
		"chimney_smoke", "hot_spring_steam":
			z_index = 6
			_init_rising_puffs(5 if prop_kind == "chimney_smoke" else 6)
		"marsh_fireflies", "canopy_spores":
			z_index = 9
			_init_floating_motes(8)
		"campfire_embers":
			z_index = 0
			_init_rising_puffs(6)
			_mount_additive_halo(34.0, Color("#FF9E2C"), 0.28)
		"wind_wheel":
			z_index = 0
			_mount_additive_halo(18.0, Color("#FFB84A"), 0.16)
		"storm_glass_glint":
			z_index = 0
			_mount_additive_halo(20.0, Color("#4AE6FF"), 0.18)
		_:
			z_index = 0
	queue_redraw()


func _mount_additive_halo(radius: float, col: Color, alpha: float) -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo_node = _WarmGlowHalo2D.new()
	_halo_node.name = "WarmGlowHalo"
	_halo_node.material = mat
	_halo_node.radius_px = radius * prop_scale
	_halo_node.halo_color = col
	_halo_node.base_alpha = alpha
	_halo_node.phase = phase_offset
	add_child(_halo_node)


func _init_rising_puffs(count: int) -> void:
	_particles.clear()
	for i in range(count):
		_particles.append({
			"age": float(i) / float(maxi(1, count)),
			"x_off": _rng.randf_range(-5.0, 5.0),
			"drift": _rng.randf_range(-6.0, 8.0),
			"speed": _rng.randf_range(0.28, 0.45),
			"size": _rng.randf_range(2.0, 4.5),
		})


func _init_floating_motes(count: int) -> void:
	_particles.clear()
	for i in range(count):
		_particles.append({
			"origin": Vector2(_rng.randf_range(-34.0, 34.0), _rng.randf_range(-24.0, 24.0)),
			"amp": Vector2(_rng.randf_range(5.0, 14.0), _rng.randf_range(4.0, 11.0)),
			"freq": _rng.randf_range(0.6, 1.3),
			"phase": _rng.randf_range(0.0, TAU),
			"size": _rng.randf_range(1.4, 2.5),
		})


func _process(delta: float) -> void:
	anim_time += delta
	if prop_kind in ["chimney_smoke", "hot_spring_steam", "campfire_embers"]:
		for pt in _particles:
			pt["age"] = fposmod(float(pt["age"]) + delta * float(pt["speed"]), 1.0)
	if is_instance_valid(_halo_node):
		(_halo_node as _WarmGlowHalo2D).anim_t = anim_time
		_halo_node.queue_redraw()
	if prop_kind in [
		"wind_wheel", "storm_glass_glint", "chimney_smoke", "hot_spring_steam",
		"shore_foam", "harbor_buoy", "harbor_boat", "swaying_fern",
		"marsh_fireflies", "canopy_spores", "campfire_embers"
	]:
		queue_redraw()


func _draw() -> void:
	var s: float = prop_scale
	var t: float = anim_time + phase_offset
	match prop_kind:
		"wind_wheel":
			_draw_wind_wheel(t, s)
		"storm_glass_glint":
			_draw_storm_glass(t, s)
		"chimney_smoke":
			_draw_rising_clouds(Color(0.84, 0.82, 0.80, 0.56), 24.0 * s, s)
		"hot_spring_steam":
			_draw_rising_clouds(Color(0.88, 0.96, 1.0, 0.46), 20.0 * s, s * 1.15)
		"shore_foam":
			_draw_shore_foam(t, s)
		"harbor_buoy":
			_draw_harbor_buoy(t, s)
		"harbor_boat":
			_draw_harbor_boat(t, s)
		"swaying_fern":
			_draw_swaying_fern(t, s)
		"marsh_fireflies":
			_draw_floating_motes(t, Color("#76FFCC"), Color("#F4D44E"), s)
		"canopy_spores":
			_draw_floating_motes(t, Color("#D8F674"), Color("#86E878"), s)
		"campfire_embers":
			_draw_campfire_embers(t, s)
		"drying_herb_rack":
			_draw_drying_herb_rack(s)
		"apricorn_ore_barrels":
			_draw_apricorn_ore_barrels(s)
		"fossil_crates":
			_draw_fossil_crates(s)
		"market_crates":
			_draw_market_crates(s)
		"garden_planter":
			_draw_garden_planter(t, s)
		"warm_window_halo":
			pass # Drawn cleanly via additive child halo


func _draw_wind_wheel(t: float, s: float) -> void:
	# Ground shadow
	draw_circle(Vector2(0.0, 3.0 * s), 9.0 * s, Color(0.02, 0.03, 0.06, 0.34))
	# Carved basalt base + bronze-braced timber mast
	draw_rect(Rect2(-6.0 * s, -4.0 * s, 12.0 * s, 7.0 * s), Color("#2A2C34"))
	draw_rect(Rect2(-5.0 * s, -4.0 * s, 10.0 * s, 2.0 * s), Color("#8C6239"))
	draw_rect(Rect2(-2.5 * s, -28.0 * s, 5.0 * s, 25.0 * s), Color("#634224"))
	draw_rect(Rect2(-2.5 * s, -28.0 * s, 1.5 * s, 25.0 * s), Color("#3E2815"))
	draw_rect(Rect2(-4.0 * s, -16.0 * s, 8.0 * s, 2.0 * s), Color("#8C6239"))
	# Rotating 4-blade wooden & canvas wind-wheel hub
	var hub := Vector2(0.0, -26.0 * s)
	var base_ang := t * 1.15
	for i in range(4):
		var ang := base_ang + float(i) * (PI * 0.5)
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		var tip := hub + dir * 16.0 * s
		# Canvas sail panel
		var sail := PackedVector2Array([
			hub + dir * 4.0 * s,
			tip,
			tip + perp * 4.5 * s,
			hub + dir * 4.5 * s + perp * 3.8 * s,
		])
		draw_colored_polygon(sail, Color("#E7D6B1") if i % 2 == 0 else Color("#D4BE92"))
		draw_line(hub, tip, Color("#5A3B1E"), 2.0 * s)
		draw_line(tip, tip + perp * 4.5 * s, Color("#8C6239"), 1.0 * s)
	# Aged-bronze hub & glowing amber center bolt
	draw_circle(hub, 3.5 * s, Color("#8C6239"))
	draw_circle(hub, 1.8 * s, Color("#F4A236"))


func _draw_storm_glass(t: float, s: float) -> void:
	draw_circle(Vector2(0.0, 2.0 * s), 7.5 * s, Color(0.02, 0.04, 0.07, 0.34))
	var base_poly := PackedVector2Array([
		Vector2(-7.0, 2.0) * s, Vector2(-5.0, -5.0) * s, Vector2(5.0, -5.0) * s, Vector2(7.0, 2.0) * s,
	])
	draw_colored_polygon(base_poly, Color("#2A2D36"))
	var crystal_main := PackedVector2Array([
		Vector2(-4.0, -3.0) * s, Vector2(-2.0, -17.0) * s, Vector2(1.0, -20.0) * s, Vector2(4.0, -3.0) * s,
	])
	var crystal_side := PackedVector2Array([
		Vector2(2.0, -2.0) * s, Vector2(6.0, -13.0) * s, Vector2(8.0, -11.0) * s, Vector2(5.5, -1.0) * s,
	])
	draw_colored_polygon(crystal_main, Color("#34A8C8"))
	draw_colored_polygon(crystal_side, Color("#247A9A"))
	draw_line(Vector2(-1.0, -16.0) * s, Vector2(0.0, -5.0) * s, Color("#A4F4FF"), 1.4 * s)
	var glint := pow(maxf(0.0, sin(t * 3.4)), 4.0)
	if glint > 0.15:
		var gp := Vector2(0.5, -16.5) * s
		var r := (2.5 + glint * 3.0) * s
		draw_line(gp + Vector2(-r, 0), gp + Vector2(r, 0), Color(0.95, 1.0, 1.0, glint), 1.2)
		draw_line(gp + Vector2(0, -r), gp + Vector2(0, r), Color(1.0, 0.86, 0.42, glint), 1.2)


func _draw_rising_clouds(col: Color, max_rise: float, s: float) -> void:
	for pt in _particles:
		var age: float = float(pt["age"])
		var py: float = -age * max_rise
		var px: float = float(pt["x_off"]) + sin(age * 4.2 + phase_offset) * 3.0 + age * float(pt["drift"]) * 0.5
		var rad: float = (float(pt["size"]) + age * 3.2) * s
		var a: float = sin(age * PI) * col.a
		draw_circle(Vector2(roundf(px), roundf(py)), rad, Color(col.r, col.g, col.b, a))


func _draw_shore_foam(t: float, s: float) -> void:
	var wave := sin(t * 2.4)
	var ox := roundf(wave * 2.5 * s)
	for row in range(3):
		var ry := float(row - 1) * 14.0 * s
		var w := (12.0 + sin(t * 2.1 + float(row)) * 3.0) * s
		draw_rect(Rect2(ox - 2.0 * s, ry, 3.0 * s, w), Color(0.86, 0.98, 1.0, 0.62))
		draw_rect(Rect2(ox + 2.0 * s, ry + 2.0 * s, 2.0 * s, w * 0.7), Color(0.56, 0.90, 0.98, 0.42))


func _draw_harbor_buoy(t: float, s: float) -> void:
	var bob := roundf(sin(t * 2.6) * 2.0 * s)
	var rip := 8.0 * s + sin(t * 2.6) * 2.0 * s
	draw_arc(Vector2(0.0, 3.0 * s), rip, 0.0, TAU, 16, Color(0.76, 0.96, 1.0, 0.35), 1.0)
	draw_rect(Rect2(-5.0 * s, bob - 3.0 * s, 10.0 * s, 6.0 * s), Color("#B8462A"))
	draw_rect(Rect2(-4.0 * s, bob - 2.0 * s, 8.0 * s, 2.0 * s), Color("#F2E5C6"))
	draw_rect(Rect2(-2.0 * s, bob - 10.0 * s, 4.0 * s, 7.0 * s), Color("#8C6239"))
	var pulse := 0.55 + 0.45 * sin(t * 4.5)
	draw_circle(Vector2(0.0, bob - 11.0 * s), 2.5 * s, Color(1.0, 0.74, 0.22, pulse))


func _draw_harbor_boat(t: float, s: float) -> void:
	var bob := roundf(sin(t * 2.0) * 1.8 * s)
	# Water ripple ring
	draw_rect(Rect2(-16.0 * s, bob + 5.0 * s, 32.0 * s, 2.0 * s), Color(0.78, 0.96, 1.0, 0.38))
	# Wooden harbor skiff hull
	var hull := PackedVector2Array([
		Vector2(-15.0, bob - 2.0) * s, Vector2(15.0, bob - 2.0) * s,
		Vector2(11.0, bob + 5.0) * s, Vector2(-11.0, bob + 5.0) * s,
	])
	draw_colored_polygon(hull, Color("#6D4424"))
	draw_rect(Rect2(-13.0 * s, bob - 3.0 * s, 26.0 * s, 2.5 * s), Color("#9E6838"))
	draw_rect(Rect2(-4.0 * s, bob - 1.5 * s, 8.0 * s, 2.0 * s), Color("#4A2C16"))
	# Little mast & amber stern lantern
	draw_rect(Rect2(-1.0 * s, bob - 14.0 * s, 2.0 * s, 12.0 * s), Color("#59371D"))
	var sail := PackedVector2Array([
		Vector2(1.0, bob - 13.0) * s, Vector2(9.0, bob - 6.0) * s, Vector2(1.0, bob - 4.0) * s,
	])
	draw_colored_polygon(sail, Color("#EFE3C8"))
	draw_circle(Vector2(-11.0 * s, bob - 5.0 * s), 2.0 * s, Color("#F4A236"))


func _draw_swaying_fern(t: float, s: float) -> void:
	var sway := sin(t * 2.2) * 2.8 * s
	draw_circle(Vector2(0.0, 2.0 * s), 7.5 * s, Color(0.02, 0.04, 0.04, 0.28))
	var fronds: Array[Vector2] = [
		Vector2(-10.0, -5.0), Vector2(-6.0, -11.0), Vector2(0.0, -13.0),
		Vector2(6.0, -11.0), Vector2(10.0, -5.0),
	]
	for i in range(fronds.size()):
		var tip: Vector2 = fronds[i] * s + Vector2(sway * (0.6 + float(i % 2) * 0.4), 0.0)
		var col := Color("#2F7D3E") if i % 2 == 0 else Color("#4AA64E")
		draw_line(Vector2(0.0, 1.0 * s), tip, col, 2.6 * s)
		draw_circle(tip, 1.8 * s, Color("#7AD46A"))


func _draw_floating_motes(t: float, col_a: Color, col_b: Color, s: float) -> void:
	for i in range(_particles.size()):
		var m: Dictionary = _particles[i]
		var orig: Vector2 = m["origin"] as Vector2
		var amp: Vector2 = m["amp"] as Vector2
		var freq: float = float(m["freq"])
		var ph: float = float(m["phase"])
		var sz: float = float(m["size"]) * s
		var p := orig + Vector2(sin(t * freq + ph) * amp.x, cos(t * freq * 0.8 + ph) * amp.y)
		var glow_a := 0.35 + 0.60 * (0.5 + 0.5 * sin(t * 3.1 + ph))
		var base_c := col_a if i % 2 == 0 else col_b
		draw_circle(p, sz * 1.9, Color(base_c.r, base_c.g, base_c.b, glow_a * 0.28))
		draw_rect(Rect2(roundf(p.x), roundf(p.y), sz, sz), Color(base_c.r, base_c.g, base_c.b, glow_a))


func _draw_campfire_embers(t: float, s: float) -> void:
	# Stone fire ring + crossed logs + animated flickering flame + rising sparks
	for i in range(8):
		var a := float(i) * TAU / 8.0
		draw_rect(Rect2(cos(a) * 8.5 * s - 2.0 * s, 1.0 * s + sin(a) * 5.0 * s - 1.5 * s, 4.0 * s, 3.0 * s), Color("#3A3C46"))
	draw_line(Vector2(-6.0, 2.0) * s, Vector2(6.0, -1.0) * s, Color("#56321B"), 2.5 * s)
	draw_line(Vector2(-6.0, -1.0) * s, Vector2(6.0, 2.0) * s, Color("#6D4123"), 2.5 * s)
	var fl := sin(t * 9.5) * 1.6 * s
	var outer := PackedVector2Array([
		Vector2(-4.5, 1.0) * s, Vector2(-5.0, -4.0) * s, Vector2(fl * 0.5, -12.0 * s - absf(fl)),
		Vector2(5.0, -4.0) * s, Vector2(4.5, 1.0) * s,
	])
	var inner := PackedVector2Array([
		Vector2(-2.5, 0.5) * s, Vector2(-2.5, -3.5) * s, Vector2(fl * 0.3, -7.5 * s),
		Vector2(2.5, -3.5) * s, Vector2(2.5, 0.5) * s,
	])
	draw_colored_polygon(outer, Color("#E4521E"))
	draw_colored_polygon(inner, Color("#FFDC68"))
	for pt in _particles:
		var age: float = float(pt["age"])
		var py: float = -6.0 * s - age * 22.0 * s
		var px: float = float(pt["x_off"]) + sin(age * 7.0 + phase_offset) * 3.0
		draw_rect(Rect2(roundf(px), roundf(py), 1.6 * s, 1.6 * s), Color(1.0, 0.72, 0.24, (1.0 - age) * 0.9))


func _draw_drying_herb_rack(s: float) -> void:
	draw_rect(Rect2(-12.0 * s, 2.0 * s, 24.0 * s, 3.0 * s), Color(0.02, 0.03, 0.06, 0.32))
	draw_rect(Rect2(-11.0 * s, -16.0 * s, 2.5 * s, 19.0 * s), Color("#5E3A1E"))
	draw_rect(Rect2(8.5 * s, -16.0 * s, 2.5 * s, 19.0 * s), Color("#5E3A1E"))
	draw_rect(Rect2(-12.0 * s, -15.0 * s, 24.0 * s, 2.5 * s), Color("#8C6239"))
	for hx in [-7.0, -2.0, 3.0, 6.5]:
		var hc := Color("#4A9C48") if int(absf(hx)) % 2 == 1 else Color("#D8A842")
		draw_rect(Rect2(hx * s - 1.5 * s, -12.5 * s, 3.0 * s, 8.5 * s), hc)
		draw_rect(Rect2(hx * s - 1.5 * s, -12.5 * s, 3.0 * s, 1.5 * s), Color("#A46834"))


func _draw_apricorn_ore_barrels(s: float) -> void:
	draw_circle(Vector2(0.0, 3.0 * s), 11.0 * s, Color(0.02, 0.03, 0.06, 0.34))
	# Two staved timber barrels with aged-bronze hoops + colorful Apricorns / raw amber ore on top
	for bx in [-6.5, 5.5]:
		draw_rect(Rect2((bx - 4.5) * s, -11.0 * s, 9.0 * s, 13.0 * s), Color("#6E4424"))
		draw_rect(Rect2((bx - 4.5) * s, -8.5 * s, 9.0 * s, 1.5 * s), Color("#8C6239"))
		draw_rect(Rect2((bx - 4.5) * s, -2.5 * s, 9.0 * s, 1.5 * s), Color("#8C6239"))
		draw_rect(Rect2((bx - 3.5) * s, -12.0 * s, 7.0 * s, 2.5 * s), Color("#3B2414"))
	# Red/Blue/Yellow Apricorns & glowing Amber Ore chunks
	draw_circle(Vector2(-8.0 * s, -11.5 * s), 2.0 * s, Color("#E44A3A"))
	draw_circle(Vector2(-5.0 * s, -11.5 * s), 2.0 * s, Color("#3A8AE4"))
	draw_circle(Vector2(4.0 * s, -11.5 * s), 2.0 * s, Color("#F4A236"))
	draw_circle(Vector2(7.0 * s, -11.5 * s), 2.0 * s, Color("#5AC258"))


func _draw_fossil_crates(s: float) -> void:
	draw_rect(Rect2(-13.0 * s, 2.0 * s, 26.0 * s, 4.0 * s), Color(0.02, 0.03, 0.06, 0.34))
	# Bottom two fossil expedition crates + top crate with amber ammonite seal
	draw_rect(Rect2(-12.0 * s, -9.0 * s, 12.0 * s, 11.0 * s), Color("#7A522C"))
	draw_rect(Rect2(-12.0 * s, -9.0 * s, 12.0 * s, 11.0 * s), Color("#422A15"), false, 1.0)
	draw_rect(Rect2(1.0 * s, -9.0 * s, 11.0 * s, 11.0 * s), Color("#684424"))
	draw_rect(Rect2(1.0 * s, -9.0 * s, 11.0 * s, 11.0 * s), Color("#422A15"), false, 1.0)
	draw_rect(Rect2(-7.0 * s, -18.0 * s, 12.0 * s, 10.0 * s), Color("#8C6239"))
	draw_rect(Rect2(-7.0 * s, -18.0 * s, 12.0 * s, 10.0 * s), Color("#422A15"), false, 1.0)
	# Amber fossil seal + sticking-out pickaxe handle
	draw_circle(Vector2(-1.0 * s, -13.0 * s), 2.6 * s, Color("#F4A236"))
	draw_line(Vector2(5.0, -9.0) * s, Vector2(11.0, -17.0) * s, Color("#B8986A"), 1.8 * s)


func _draw_market_crates(s: float) -> void:
	draw_rect(Rect2(-11.0 * s, 2.0 * s, 22.0 * s, 3.5 * s), Color(0.02, 0.03, 0.06, 0.32))
	draw_rect(Rect2(-10.0 * s, -10.0 * s, 11.0 * s, 12.0 * s), Color("#7B522D"))
	draw_rect(Rect2(-10.0 * s, -10.0 * s, 11.0 * s, 12.0 * s), Color("#422B16"), false, 1.0)
	draw_rect(Rect2(2.0 * s, -8.0 * s, 9.0 * s, 10.0 * s), Color("#325878"))
	draw_rect(Rect2(2.0 * s, -8.0 * s, 9.0 * s, 10.0 * s), Color("#8C6239"), false, 1.0)
	draw_circle(Vector2(-5.0 * s, -11.0 * s), 2.2 * s, Color("#F4A236"))
	draw_circle(Vector2(6.5 * s, -9.0 * s), 2.2 * s, Color("#4AC4D8"))


func _draw_garden_planter(t: float, s: float) -> void:
	draw_rect(Rect2(-13.0 * s, 2.0 * s, 26.0 * s, 3.5 * s), Color(0.02, 0.03, 0.06, 0.30))
	draw_rect(Rect2(-12.0 * s, -7.0 * s, 24.0 * s, 9.0 * s), Color("#5E5A54"))
	draw_rect(Rect2(-12.0 * s, -7.0 * s, 24.0 * s, 2.0 * s), Color("#8C6239"))
	draw_rect(Rect2(-10.0 * s, -5.5 * s, 20.0 * s, 5.0 * s), Color("#3D2B1C"))
	var sway := sin(t * 2.0) * 1.4 * s
	for gx in [-7.0, -2.0, 3.0, 7.5]:
		draw_line(Vector2(gx * s, -4.5 * s), Vector2(gx * s + sway, -11.0 * s), Color("#4EA84E"), 2.0 * s)
		draw_circle(Vector2(gx * s + sway, -11.5 * s), 1.8 * s, Color("#F4A236") if int(absf(gx)) % 2 == 1 else Color("#F26C54"))


class _WarmGlowHalo2D extends Node2D:
	var radius_px: float = 28.0
	var halo_color: Color = Color("#FFAE38")
	var base_alpha: float = 0.24
	var phase: float = 0.0
	var anim_t: float = 0.0

	func _draw() -> void:
		var flicker := 0.88 + 0.12 * sin(anim_t * 3.8 + phase)
		var a := base_alpha * flicker
		draw_circle(Vector2.ZERO, radius_px, Color(halo_color.r, halo_color.g, halo_color.b, a * 0.22))
		draw_circle(Vector2.ZERO, radius_px * 0.62, Color(halo_color.r, halo_color.g, halo_color.b, a * 0.42))
		draw_circle(Vector2.ZERO, radius_px * 0.30, Color(halo_color.r, halo_color.g, halo_color.b, a * 0.68))
