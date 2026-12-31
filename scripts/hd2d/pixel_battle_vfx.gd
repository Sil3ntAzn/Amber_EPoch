class_name PixelBattleVFX
extends RefCounted

## Crisp 16-bit Pokémon Black 2 & White 2 Pixel-Art Battle VFX & Turf Generator.
## Produces cached TEXTURE_FILTER_NEAREST billboard sprites & pixel spark bursts
## replacing all raw 3D spheres, cylinders, and bubble domes in HD2DBattleStage.

const HD2D_VFX_MOVES_DIR: String = "res://assets/vfx/moves/"

static var _tex_cache: Dictionary = {}
static var _hd2d_sheet_cache: Dictionary = {}


static func clear_cache() -> void:
	_tex_cache.clear()
	_hd2d_sheet_cache.clear()


static func _load_hd2d_move_tex(filename: String) -> Texture2D:
	if _hd2d_sheet_cache.has(filename):
		return _hd2d_sheet_cache[filename] as Texture2D
	var res_path := HD2D_VFX_MOVES_DIR + filename
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_hd2d_sheet_cache[filename] = tex
	return tex


static func get_hd2d_action_sheet(style: String) -> Texture2D:
	## Hand-crafted 256x64 (4-frame 64x64) HD-2D physical combat sprite sheets.
	match style.strip_edges().to_lower():
		"claw":
			return _load_hd2d_move_tex("vfx_claw_4f.png")
		"bite":
			return _load_hd2d_move_tex("vfx_bite_4f.png")
		"slash":
			return _load_hd2d_move_tex("vfx_slash_4f.png")
		_:
			return _load_hd2d_move_tex("vfx_slam_4f.png")


static func get_hd2d_element_sheet(element_type: String, col: Color = Color.WHITE) -> Texture2D:
	## Hand-crafted 256x64 (4-frame 64x64) HD-2D elemental VFX sheets covering all 18 types.
	var elem := _resolve_element(col, element_type)
	match elem:
		"fire":
			return _load_hd2d_move_tex("vfx_fire_4f.png")
		"water":
			return _load_hd2d_move_tex("vfx_water_4f.png")
		"electric":
			return _load_hd2d_move_tex("vfx_electric_4f.png")
		"ice":
			return _load_hd2d_move_tex("vfx_ice_4f.png")
		"grass", "bug":
			return _load_hd2d_move_tex("vfx_grass_4f.png")
		"rock", "ground":
			return _load_hd2d_move_tex("vfx_rock_4f.png")
		"flying":
			return _load_hd2d_move_tex("vfx_wind_4f.png")
		"steel":
			return _load_hd2d_move_tex("vfx_steel_4f.png")
		"poison":
			return _load_hd2d_move_tex("vfx_poison_4f.png")
		"psychic", "fairy":
			return _load_hd2d_move_tex("vfx_psychic_4f.png")
		"ghost", "dark", "eclipse", "shadow":
			return _load_hd2d_move_tex("vfx_shadow_4f.png")
		"dragon", "primal", "amber":
			return _load_hd2d_move_tex("vfx_dragon_4f.png")
		_:
			return _load_hd2d_move_tex("vfx_slam_4f.png")


static func get_hd2d_status_sheet(style: String) -> Texture2D:
	## Hand-crafted 256x64 (4-frame 64x64) HD-2D status, shield & legendary ultimate sheets.
	match style.strip_edges().to_lower():
		"aura_up", "buff":
			return _load_hd2d_move_tex("vfx_buff_aura_4f.png")
		"heal_rise", "heal":
			return _load_hd2d_move_tex("vfx_heal_aura_4f.png")
		"barrier_hex", "shield", "guard":
			return _load_hd2d_move_tex("vfx_shield_hex_4f.png")
		"aura_down", "debuff":
			return _load_hd2d_move_tex("vfx_shadow_4f.png")
		_:
			return _load_hd2d_move_tex("vfx_legendary_nova_4f.png")


static func get_hd2d_beam_texture(element_type: String, col: Color = Color.WHITE) -> Texture2D:
	## Hand-crafted 256x64 seamless scrolling HD-2D elemental beams.
	var elem := _resolve_element(col, element_type)
	match elem:
		"fire":
			return _load_hd2d_move_tex("vfx_beam_fire.png")
		"water", "ice":
			return _load_hd2d_move_tex("vfx_beam_water.png")
		"electric", "normal", "fighting", "rock", "ground", "steel", "flying":
			return _load_hd2d_move_tex("vfx_beam_electric.png")
		_:
			return _load_hd2d_move_tex("vfx_beam_cosmic.png")


static func get_hd2d_element_tint(element_type: String, col: Color = Color.WHITE, is_beam: bool = false) -> Color:
	## Preserves native hand-crafted pixel palettes for dedicated sheets while softly tinting shared types.
	var elem := _resolve_element(col, element_type)
	if is_beam:
		match elem:
			"fire", "water", "electric", "psychic", "dragon", "ghost", "dark", "fairy":
				return Color.WHITE
			"ice":
				return Color(0.84, 0.98, 1.0, 1.0)
			"grass", "bug":
				return Color(0.58, 1.0, 0.62, 1.0)
			"poison":
				return Color(0.88, 0.56, 1.0, 1.0)
			"steel":
				return Color(0.82, 0.92, 1.0, 1.0)
			_:
				return Color.WHITE.lerp(col.lightened(0.28), 0.32)
	match elem:
		"fire", "water", "electric", "ice", "grass", "rock", "ground", "flying", "steel", "poison", "psychic", "ghost", "dark", "dragon", "primal", "amber", "normal":
			return Color.WHITE
		"bug":
			return Color(0.86, 1.0, 0.62, 1.0)
		"fairy":
			return Color(1.0, 0.88, 0.96, 1.0)
		"fighting":
			return Color(1.0, 0.78, 0.68, 1.0)
		_:
			return Color.WHITE.lerp(col.lightened(0.25), 0.25)


static func _cache_key(prefix: String, col: Color) -> String:
	return "%s_%02x%02x%02x" % [prefix, int(col.r * 255.0), int(col.g * 255.0), int(col.b * 255.0)]


static func _resolve_element(col: Color, element_type: String = "") -> String:
	var e := element_type.strip_edges().to_lower()
	if not e.is_empty():
		return e
	return _classify_element(col)


static func _classify_element(col: Color) -> String:
	# Fallback color-based classification when callers omit element_type
	if col.r > 0.78 and col.g < 0.62 and col.b < 0.35:
		return "fire"
	if col.b > 0.72 and col.r < 0.45:
		return "water"
	if col.g > 0.66 and col.r < 0.48 and col.b < 0.52:
		return "grass"
	if col.r > 0.80 and col.g > 0.70 and col.b < 0.38:
		return "electric"
	if col.b > 0.82 and col.g > 0.78 and col.r > 0.42:
		return "ice"
	if col.r > 0.80 and col.b > 0.62 and col.g < 0.62:
		return "psychic"
	if col.r > 0.60 and col.b > 0.65 and col.g < 0.45:
		return "poison"
	return "energy"


static func _set_px_safe(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
		img.set_pixel(x, y, c)


static func _apply_pixel_outline(img: Image, outline_col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var marks: Array[Vector2i] = []
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.15:
				continue
			var has_solid := false
			for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and nx < w and ny >= 0 and ny < h and img.get_pixel(nx, ny).a > 0.55:
					has_solid = true
					break
			if has_solid:
				marks.append(Vector2i(x, y))
	for pt in marks:
		img.set_pixel(pt.x, pt.y, outline_col)


static func get_move_action_texture(style: String, col: Color, element_type: String = "") -> ImageTexture:
	## Bespoke 16-bit pixel-art animated combat overlays for unmistakable move identity:
	##   - "claw"  : triple diagonal glowing claw-rake marks with dark outline
	##   - "bite"  : snapping upper/lower jagged pixel fangs chomp
	##   - "slash" : sweeping crescent blade arc with white-hot leading edge
	##   - "slam"  : radial kinetic shock-impact star with motion lines
	var st := style.strip_edges().to_lower()
	var elem := _resolve_element(col, element_type)
	var key := _cache_key("act_" + st + "_" + elem, col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture

	var sz := 36
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.99, 0.92, 1.0)
	var mid := col.lightened(0.22)
	mid.a = 1.0
	var dark := col.darkened(0.45)
	dark.a = 1.0
	var outline := Color(0.06, 0.05, 0.09, 0.96)

	match st:
		"claw":
			# Three sweeping diagonal claw gashes (top-left -> bottom-right)
			for ci in [-1, 0, 1]:
				var off_x: float = float(ci) * 6.5
				var off_y: float = float(ci) * -3.5
				for step in range(26):
					var u := float(step) / 25.0
					var px := 6.0 + u * 23.0 + off_x * 0.72
					var py := 7.0 + u * 21.0 + off_y * 0.72 + sin(u * PI) * -2.2
					var half_w := maxf(0.6, sin(u * PI) * 2.4)
					for dy in range(-3, 4):
						for dx in range(-3, 4):
							var d := sqrt(float(dx * dx + dy * dy))
							if d <= half_w:
								var c := hi if d <= half_w * 0.45 else mid
								_set_px_safe(img, int(round(px)) + dx, int(round(py)) + dy, c)
			_apply_pixel_outline(img, outline)
		"bite":
			# Upper & lower rows of razor white/elemental pixel fangs closing together!
			var fang_xs: Array[int] = [7, 13, 19, 25]
			for fi in range(fang_xs.size()):
				var fx := fang_xs[fi]
				var fang_len := 10 if (fi == 0 or fi == 3) else 7
				# Upper jaw fangs pointing down
				for fy in range(fang_len):
					var hw := maxi(0, int(round((1.0 - float(fy) / float(fang_len)) * 2.6)))
					for dx in range(-hw, hw + 1):
						var c := hi if abs(dx) < hw else mid
						_set_px_safe(img, fx + dx, 4 + fy, c)
				# Lower jaw fangs pointing up
				for fy in range(fang_len):
					var hw := maxi(0, int(round((1.0 - float(fy) / float(fang_len)) * 2.6)))
					for dx in range(-hw, hw + 1):
						var c := hi if abs(dx) < hw else mid
						_set_px_safe(img, fx + 2 + dx, 31 - fy, c)
			# Crimson-gold chomp impact streak across center
			for x in range(6, 30):
				_set_px_safe(img, x, 17, mid)
				_set_px_safe(img, x, 18, hi)
			_apply_pixel_outline(img, outline)
		"slash":
			# Dramatic curved crescent sword/blade arc
			for y in range(sz):
				for x in range(sz):
					var dx := float(x) - 16.0
					var dy := float(y) - 18.0
					var r_out := sqrt(dx * dx + dy * dy)
					var r_in := sqrt((dx + 5.2) * (dx + 5.2) + (dy - 1.5) * (dy - 1.5))
					if dx > -4.0 and r_out <= 15.0 and r_in >= 11.2:
						var c := hi if r_out > 13.0 else (mid if r_out > 11.4 else dark)
						img.set_pixel(x, y, c)
			_apply_pixel_outline(img, outline)
		_:
			# Kinetic physical slam / tackle starburst with radial speed lines
			for y in range(sz):
				for x in range(sz):
					var dx := float(x) - 17.5
					var dy := float(y) - 17.5
					var d := sqrt(dx * dx + dy * dy)
					var ang := atan2(dy, dx)
					var spike := 9.2 + absf(sin(ang * 4.0)) * 5.8
					if d <= spike:
						var c := hi if d < 4.5 else (mid if d < spike * 0.72 else dark)
						img.set_pixel(x, y, c)
			_apply_pixel_outline(img, outline)

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_projectile_texture(col: Color, element_type: String = "", move_id: String = "") -> ImageTexture:
	var elem := _resolve_element(col, element_type)
	var mid_l := move_id.strip_edges().to_lower()
	var special_shape := ""
	if mid_l == "heart_wave_splash":
		special_shape = "heart"
	elif mid_l in ["spider_web", "sticky_web"]:
		special_shape = "web"
	var key := _cache_key("proj_" + elem + "_" + special_shape, col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture

	var w := 36
	var h := 26
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var core_hi := Color(1.0, 0.99, 0.90, 1.0)
	var mid := col.lightened(0.20)
	mid.a = 1.0
	var dark := col.darkened(0.34)
	dark.a = 1.0
	var outline := col.darkened(0.68)
	outline.a = 0.96

	var cx := 23.0
	var cy := 13.0

	if special_shape == "heart":
		# Glowing amber-rose heart wave crest for Enhydrug's Heart-Wave Splash!
		for y in range(h):
			for x in range(w):
				var nx := (float(x) - 19.0) / 8.5
				var ny := -(float(y) - 12.5) / 8.0
				var hv := pow(nx * nx + ny * ny - 1.0, 3.0) - nx * nx * ny * ny * ny
				if hv <= 0.0:
					var d := sqrt(nx * nx + ny * ny)
					if d < 0.42:
						img.set_pixel(x, y, Color(1.0, 0.98, 0.92, 1.0))
					elif d < 0.78:
						img.set_pixel(x, y, Color(1.0, 0.62, 0.84, 1.0))
					else:
						img.set_pixel(x, y, Color(0.92, 0.36, 0.66, 0.98))
		_apply_pixel_outline(img, Color(0.32, 0.10, 0.24, 0.95))
		for sp in [Vector2i(4, 10), Vector2i(7, 16), Vector2i(3, 13), Vector2i(10, 6), Vector2i(11, 20)]:
			_set_px_safe(img, sp.x, sp.y, Color(0.62, 0.94, 1.0, 0.92))
	elif special_shape == "web":
		# Crisp pixel spider-web net projectile
		for y in range(h):
			for x in range(w):
				var dx := float(x) - 18.0
				var dy := float(y) - 13.0
				var d := sqrt(dx * dx + dy * dy)
				if d > 10.8:
					continue
				var ang := atan2(dy, dx)
				var spoke := absf(fmod(absf(ang), PI / 4.0) - PI / 8.0) < 0.14
				var ring := absf(d - 4.0) < 0.7 or absf(d - 7.5) < 0.7 or absf(d - 10.2) < 0.7
				if spoke or ring:
					img.set_pixel(x, y, Color(0.94, 0.98, 0.90, 0.95) if d < 7.8 else Color(0.72, 0.84, 0.68, 0.88))
	else:
		match elem:
			"fire":
				# Crisp BW2 jagged fireball comet with white-gold heart, flame tongues & trailing embers!
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx * 1.12 + dy * dy * 1.32)
						var tail_t := clampf((cx - float(x)) / 20.0, 0.0, 1.0)
						var flame_wave := sin(float(x) * 0.62 + float(y) * 0.45) * 1.8 + cos(float(y) * 0.88) * 1.2
						var tail_half_h := maxf(0.0, (1.0 - tail_t * 0.86) * 7.8 + flame_wave * tail_t)
						if d < 3.8:
							img.set_pixel(x, y, core_hi)
						elif d < 6.8 + sin(atan2(dy, dx) * 5.0) * 1.2:
							img.set_pixel(x, y, Color(1.0, 0.84, 0.24, 1.0))
						elif d < 9.2 + sin(atan2(dy, dx) * 7.0) * 1.5:
							img.set_pixel(x, y, Color(0.98, 0.36, 0.12, 1.0))
						elif x < int(cx) and x >= 3 and absf(dy) < tail_half_h:
							if absf(dy) < tail_half_h * 0.38 and tail_t < 0.68:
								img.set_pixel(x, y, Color(1.0, 0.88, 0.32, 0.96))
							elif absf(dy) < tail_half_h * 0.72:
								img.set_pixel(x, y, Color(0.98, 0.40, 0.14, 0.88))
							else:
								img.set_pixel(x, y, Color(0.72, 0.16, 0.08, 0.80))
				for sp in [Vector2i(2, 9), Vector2i(5, 18), Vector2i(8, 5), Vector2i(11, 21), Vector2i(15, 3), Vector2i(16, 22)]:
					_set_px_safe(img, sp.x, sp.y, Color(1.0, 0.86, 0.34, 0.96))
			"water":
				# Sparkling pixel hydro jet crest with seafoam curl & trailing spray droplets
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx * 1.02 + dy * dy * 1.38)
						var tail_t := clampf((cx - float(x)) / 20.0, 0.0, 1.0)
						var ripple := sin(float(x) * 0.72) * 1.5
						var tail_h := maxf(0.0, (1.0 - tail_t * 0.84) * 7.0 + ripple * tail_t)
						if d < 3.6:
							img.set_pixel(x, y, Color(0.94, 0.99, 1.0, 1.0))
						elif d < 6.8:
							img.set_pixel(x, y, Color(0.30, 0.84, 1.0, 1.0))
						elif d < 8.8:
							img.set_pixel(x, y, Color(0.12, 0.46, 0.88, 0.96))
						elif x < int(cx) and x >= 3 and absf(dy) < tail_h:
							img.set_pixel(x, y, Color(0.46, 0.90, 1.0, 0.90) if absf(dy) < tail_h * 0.45 else Color(0.16, 0.56, 0.94, 0.78))
				for sp in [Vector2i(3, 8), Vector2i(7, 19), Vector2i(11, 5), Vector2i(14, 21), Vector2i(20, 4)]:
					_set_px_safe(img, sp.x, sp.y, Color(0.90, 0.99, 1.0, 0.96))
			"grass":
				# Crisp razor pixel leaf cluster with central lime vein & dark forest outline
				for y in range(h):
					for x in range(w):
						var dx := float(x) - 18.0
						var dy := float(y) - cy
						var d := sqrt(dx * dx * 0.48 + dy * dy * 1.72)
						if d < 7.6:
							if absf(dy) < 1.15 and dx > -7.5 and dx < 9.5:
								img.set_pixel(x, y, Color(0.86, 1.0, 0.62, 1.0))
							elif d < 5.2:
								img.set_pixel(x, y, Color(0.32, 0.90, 0.38, 1.0))
							elif d < 6.6:
								img.set_pixel(x, y, Color(0.14, 0.64, 0.24, 1.0))
							else:
								img.set_pixel(x, y, Color(0.06, 0.28, 0.12, 1.0))
				for sp in [Vector2i(4, 9), Vector2i(6, 17), Vector2i(10, 6), Vector2i(12, 20)]:
					_set_px_safe(img, sp.x, sp.y, Color(0.76, 1.0, 0.48, 0.92))
			"electric":
				# Jagged crackling plasma lightning orb & forked zig-zag trail
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx + dy * dy)
						if d < 3.8:
							img.set_pixel(x, y, Color(1.0, 1.0, 0.94, 1.0))
						elif d < 6.8 + sin(atan2(dy, dx) * 6.0) * 1.3:
							img.set_pixel(x, y, Color(1.0, 0.92, 0.24, 1.0))
						elif x < int(cx) and x >= 3:
							var zig := sin(float(x) * 0.92) * 4.2
							var zig2 := -sin(float(x) * 0.72 + 1.4) * 3.0
							if absf(dy - zig) < 1.5:
								img.set_pixel(x, y, Color(1.0, 0.98, 0.62, 0.98))
							elif absf(dy - zig) < 2.7 or absf(dy - zig2) < 1.2:
								img.set_pixel(x, y, Color(0.96, 0.72, 0.12, 0.86))
			"ice":
				# Faceted hexagonal glacial icicle lance with razor crystal bevels & frost sparkles
				for y in range(h):
					for x in range(w):
						var dx := float(x) - 18.0
						var dy := float(y) - cy
						var half_h := maxf(0.0, (1.0 - absf(dx - 3.0) / 14.5) * 6.4)
						if dx >= -11.0 and dx <= 15.0 and absf(dy) <= half_h:
							if dy < -half_h * 0.22:
								img.set_pixel(x, y, Color(0.92, 0.99, 1.0, 1.0))
							elif absf(dy) < 1.4:
								img.set_pixel(x, y, Color(0.60, 0.96, 1.0, 1.0))
							else:
								img.set_pixel(x, y, Color(0.28, 0.68, 0.96, 1.0))
				_apply_pixel_outline(img, Color(0.10, 0.24, 0.46, 0.96))
				for sp in [Vector2i(4, 7), Vector2i(7, 19), Vector2i(13, 5), Vector2i(26, 7), Vector2i(28, 19)]:
					_set_px_safe(img, sp.x, sp.y, Color(0.92, 0.99, 1.0, 0.95))
			"rock", "ground":
				# Craggy beveled prehistoric basalt/sandstone boulder chunk with tumbling pebbles
				for y in range(h):
					for x in range(w):
						var dx := float(x) - 20.0
						var dy := float(y) - cy
						var ang := atan2(dy, dx)
						var poly_r := 7.6 + sin(ang * 5.0 + 0.4) * 1.4 + cos(ang * 3.0) * 0.9
						var d := sqrt(dx * dx + dy * dy)
						if d <= poly_r:
							var lit := (-dx * 0.5 - dy * 0.8) / maxf(1.0, poly_r)
							var crack := absf(dx * 0.6 - dy * 0.8 - 1.2) < 0.75 and d < poly_r * 0.78
							if crack:
								img.set_pixel(x, y, dark.darkened(0.32))
							elif lit > 0.28:
								img.set_pixel(x, y, mid.lightened(0.24))
							elif lit > -0.20:
								img.set_pixel(x, y, col)
							else:
								img.set_pixel(x, y, dark)
				_apply_pixel_outline(img, Color(0.16, 0.12, 0.08, 0.98))
				# Trailing gravel chips
				for peb in [Rect2i(5, 10, 3, 2), Rect2i(9, 16, 3, 3), Rect2i(7, 5, 2, 2), Rect2i(11, 20, 2, 2)]:
					for py in range(peb.position.y, peb.position.y + peb.size.y):
						for px in range(peb.position.x, peb.position.x + peb.size.x):
							_set_px_safe(img, px, py, col.darkened(0.12))
			"amber":
				# Luminous prehistoric amber-resin sphere with suspended golden fossil-light flecks
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx + dy * dy)
						var tail_t := clampf((cx - float(x)) / 18.0, 0.0, 1.0)
						if d < 3.4:
							img.set_pixel(x, y, Color(1.0, 0.98, 0.80, 1.0))
						elif d < 6.4:
							img.set_pixel(x, y, Color(1.0, 0.74, 0.22, 1.0))
						elif d < 8.4:
							img.set_pixel(x, y, Color(0.76, 0.40, 0.08, 1.0))
						elif x < int(cx) and x >= 5 and absf(dy) < (1.0 - tail_t) * 5.2:
							img.set_pixel(x, y, Color(1.0, 0.76, 0.28, (1.0 - tail_t) * 0.85))
				_apply_pixel_outline(img, Color(0.32, 0.16, 0.04, 0.96))
			"dragon":
				# Draconic indigo-cyan spirit-flame comet with swept dorsal crest fins
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx * 1.1 + dy * dy * 1.25)
						var tail_t := clampf((cx - float(x)) / 20.0, 0.0, 1.0)
						var crest := absf(dy) - (1.0 - tail_t * 0.75) * 6.5 - sin(float(x) * 0.55) * 1.6
						if d < 3.8:
							img.set_pixel(x, y, Color(0.84, 0.98, 1.0, 1.0))
						elif d < 6.8:
							img.set_pixel(x, y, mid)
						elif d < 9.0:
							img.set_pixel(x, y, Color(0.32, 0.22, 0.86, 0.96))
						elif x < int(cx) and x >= 3 and crest < 0.0:
							img.set_pixel(x, y, Color(0.54, 0.44, 1.0, 0.88) if absf(dy) < 3.2 else Color(0.28, 0.16, 0.68, 0.78))
				for sp in [Vector2i(4, 6), Vector2i(7, 20), Vector2i(12, 4), Vector2i(15, 22)]:
					_set_px_safe(img, sp.x, sp.y, Color(0.68, 0.94, 1.0, 0.95))
			"psychic":
				# Concentric magenta-cyan hypnotic psi-wave orb with floating star motes
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx + dy * dy)
						if d < 3.2:
							img.set_pixel(x, y, Color(1.0, 0.96, 1.0, 1.0))
						elif d < 5.6:
							img.set_pixel(x, y, mid)
						elif absf(d - 8.2) < 1.25:
							img.set_pixel(x, y, Color(0.56, 0.92, 1.0, 0.92))
						elif x < int(cx) - 4 and x >= 3:
							var ring_x := float(x) - 10.0
							var dr := sqrt(ring_x * ring_x * 1.8 + dy * dy)
							if absf(dr - 5.5) < 1.1:
								img.set_pixel(x, y, Color(mid.r, mid.g, mid.b, 0.78))
			"ghost":
				# Eerie violet spectral wisp orb with twin fluttering shadow tails & eerie core glint
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx + dy * dy)
						var tail_t := clampf((cx - float(x)) / 20.0, 0.0, 1.0)
						var wisp := sin(float(x) * 0.48) * 2.4
						if d < 3.2:
							img.set_pixel(x, y, Color(0.92, 0.88, 1.0, 1.0))
						elif d < 6.4:
							img.set_pixel(x, y, Color(0.56, 0.34, 0.94, 0.96))
						elif d < 8.4:
							img.set_pixel(x, y, Color(0.22, 0.12, 0.42, 0.92))
						elif x < int(cx) and x >= 3 and absf(dy - wisp * tail_t) < (1.0 - tail_t * 0.82) * 5.8:
							img.set_pixel(x, y, Color(0.46, 0.24, 0.80, (1.0 - tail_t) * 0.84))
			"dark":
				# Jagged crimson-rimmed obsidian umbral crescent-orb
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx + dy * dy)
						var d_in := sqrt((dx + 3.2) * (dx + 3.2) + dy * dy)
						if d < 8.6 and d_in > 5.0:
							if d > 7.2:
								img.set_pixel(x, y, Color(0.96, 0.26, 0.44, 0.98))
							elif d > 5.6:
								img.set_pixel(x, y, Color(0.42, 0.16, 0.56, 0.98))
							else:
								img.set_pixel(x, y, Color(0.10, 0.07, 0.14, 0.98))
						elif d < 4.5:
							img.set_pixel(x, y, Color(0.14, 0.08, 0.20, 0.96))
				for sp in [Vector2i(5, 9), Vector2i(8, 17), Vector2i(12, 6), Vector2i(14, 20)]:
					_set_px_safe(img, sp.x, sp.y, Color(0.94, 0.28, 0.48, 0.90))
			"fairy":
				# Radiant pastel-pink moonblast starlight orb with twinkling 4-point pixel crosses
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx + dy * dy)
						if d < 4.0:
							img.set_pixel(x, y, Color(1.0, 0.98, 0.98, 1.0))
						elif d < 7.2:
							img.set_pixel(x, y, Color(1.0, 0.68, 0.90, 0.98))
						elif d < 8.8:
							img.set_pixel(x, y, Color(0.92, 0.44, 0.78, 0.88))
				for c_pt in [Vector2i(7, 8), Vector2i(11, 18), Vector2i(15, 6), Vector2i(4, 13)]:
					_set_px_safe(img, c_pt.x, c_pt.y, Color(1.0, 0.98, 0.86, 1.0))
					for o in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
						_set_px_safe(img, c_pt.x + o.x, c_pt.y + o.y, Color(1.0, 0.74, 0.92, 0.92))
			"poison":
				# Bubbling toxic sludge globule with neon-lime toxin speculars & dripping acid beads
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx + dy * dy)
						var blob := 7.4 + sin(atan2(dy, dx) * 4.0) * 1.4
						if d < blob:
							if d < 2.8 and dx < 0.0 and dy < 0.0:
								img.set_pixel(x, y, Color(0.76, 1.0, 0.36, 1.0))
							elif d < blob * 0.68:
								img.set_pixel(x, y, Color(0.78, 0.32, 0.94, 1.0))
							else:
								img.set_pixel(x, y, Color(0.46, 0.14, 0.64, 1.0))
				_apply_pixel_outline(img, Color(0.18, 0.05, 0.28, 0.96))
				for drop in [Vector2i(6, 11), Vector2i(10, 17), Vector2i(13, 8), Vector2i(8, 19)]:
					_set_px_safe(img, drop.x, drop.y, Color(0.74, 1.0, 0.34, 0.94))
					_set_px_safe(img, drop.x + 1, drop.y, Color(0.68, 0.26, 0.88, 0.94))
			"steel":
				# Gleaming metallic silver-chrome flash dart with sharp specular cross glint
				for y in range(h):
					for x in range(w):
						var dx := float(x) - 19.0
						var dy := float(y) - cy
						var half_h := maxf(0.0, (1.0 - absf(dx - 3.0) / 13.5) * 6.0)
						if dx >= -9.0 and dx <= 15.0 and absf(dy) <= half_h:
							if dy < -1.0:
								img.set_pixel(x, y, Color(0.96, 0.98, 1.0, 1.0))
							elif dy < 1.5:
								img.set_pixel(x, y, Color(0.76, 0.82, 0.90, 1.0))
							else:
								img.set_pixel(x, y, Color(0.42, 0.48, 0.58, 1.0))
				_apply_pixel_outline(img, Color(0.12, 0.15, 0.22, 0.98))
			"flying":
				# Sweeping razor-wind crescent air blade with crisp white-cyan slipstream ribbons
				for y in range(h):
					for x in range(w):
						var dx := float(x) - 21.0
						var dy := float(y) - cy
						var r_out := sqrt(dx * dx * 0.9 + dy * dy * 0.85)
						var r_in := sqrt((dx + 4.5) * (dx + 4.5) + dy * dy)
						if dx > -3.0 and r_out <= 10.5 and r_in >= 7.6:
							img.set_pixel(x, y, Color(0.96, 0.99, 1.0, 1.0) if r_out > 8.6 else Color(0.62, 0.88, 1.0, 0.92))
						elif x < 18 and x >= 3 and (absf(dy - 4.0) < 0.8 or absf(dy + 4.0) < 0.8 or absf(dy) < 0.9):
							img.set_pixel(x, y, Color(0.82, 0.96, 1.0, clampf(float(x) / 18.0, 0.25, 0.85)))
			"fighting":
				# Blazing crimson-gold aura sphere / ki-wave fist with kinetic speedlines
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx + dy * dy)
						if d < 3.8:
							img.set_pixel(x, y, Color(1.0, 0.98, 0.86, 1.0))
						elif d < 6.8:
							img.set_pixel(x, y, Color(1.0, 0.56, 0.24, 1.0))
						elif d < 8.6:
							img.set_pixel(x, y, col)
						elif x < int(cx) - 4 and x >= 3 and (absf(dy) < 1.2 or absf(absf(dy) - 4.5) < 0.9):
							img.set_pixel(x, y, Color(1.0, 0.82, 0.36, 0.88))
				_apply_pixel_outline(img, outline)
			"bug":
				# Glowing emerald-chartreuse chitin dart & buzzing pollen sparks
				for y in range(h):
					for x in range(w):
						var dx := float(x) - 20.0
						var dy := float(y) - cy
						var half_h := maxf(0.0, (1.0 - absf(dx - 2.0) / 12.0) * 5.2)
						if dx >= -8.0 and dx <= 13.0 and absf(dy) <= half_h:
							img.set_pixel(x, y, Color(0.92, 1.0, 0.62, 1.0) if absf(dy) < 1.5 else col)
				_apply_pixel_outline(img, Color(0.14, 0.24, 0.04, 0.96))
				for sp in [Vector2i(5, 8), Vector2i(8, 17), Vector2i(11, 6), Vector2i(14, 19)]:
					_set_px_safe(img, sp.x, sp.y, Color(0.88, 1.0, 0.42, 0.92))
			_:
				# Crisp multi-band elemental pixel comet with dark pixel outline
				for y in range(h):
					for x in range(w):
						var dx := float(x) - cx
						var dy := float(y) - cy
						var d := sqrt(dx * dx + dy * dy)
						var tail_t := clampf((cx - float(x)) / 18.0, 0.0, 1.0)
						var tail_h := maxf(0.0, (1.0 - tail_t * 0.90) * 6.0)
						if d < 3.6:
							img.set_pixel(x, y, core_hi)
						elif d < 6.4:
							img.set_pixel(x, y, mid)
						elif d < 8.0:
							img.set_pixel(x, y, dark)
						elif d < 8.8:
							img.set_pixel(x, y, outline)
						elif x < int(cx) and x >= 4 and absf(dy) < tail_h:
							img.set_pixel(x, y, Color(mid.r, mid.g, mid.b, (1.0 - tail_t) * 0.85))

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_beam_texture(col: Color, element_type: String = "") -> ImageTexture:
	var elem := _resolve_element(col, element_type)
	var key := _cache_key("beam_" + elem, col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w := 64
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.99, 0.92, 1.0)
	var mid := col.lightened(0.24)
	var edge := col.darkened(0.18)
	var tau_x := TAU / float(w) # Seamlessly tileable for smooth UV scrolling!
	for x in range(w):
		var ph := float(x) * tau_x
		var pulse := sin(ph * 3.0) * 1.15
		var zig := sin(ph * 6.0) * 2.4
		var helix := sin(ph * 2.0) * 4.4
		for y in range(h):
			var cy_off := float(y) - 9.5
			var dy := absf(cy_off)
			if elem == "electric":
				var dz := absf(cy_off - zig)
				if dz <= 1.5:
					img.set_pixel(x, y, hi)
				elif dz <= 3.4:
					img.set_pixel(x, y, Color(1.0, 0.92, 0.28, 0.96))
				elif absf(cy_off + zig * 0.85) <= 1.3:
					img.set_pixel(x, y, Color(0.98, 0.82, 0.24, 0.84))
			elif elem == "ice":
				var crystal := absf(fmod(float(x) * 0.25, 2.0) - 1.0) * 1.4
				if dy <= 1.9 + crystal * 0.4:
					img.set_pixel(x, y, Color(0.95, 0.99, 1.0, 1.0))
				elif dy <= 4.5 + crystal:
					img.set_pixel(x, y, Color(0.56, 0.95, 1.0, 0.95))
				elif dy <= 6.8 + crystal and (x + y) % 2 == 0:
					img.set_pixel(x, y, Color(0.24, 0.66, 0.96, 0.72))
			elif elem in ["dragon", "psychic", "ghost", "dark"]:
				var on_helix := absf(cy_off - helix) <= 1.4 or absf(cy_off + helix) <= 1.4
				if dy <= 2.1 + pulse * 0.25:
					img.set_pixel(x, y, hi)
				elif on_helix:
					img.set_pixel(x, y, mid.lightened(0.25))
				elif dy <= 4.8 + pulse * 0.55:
					img.set_pixel(x, y, Color(mid.r, mid.g, mid.b, 0.90))
				elif dy <= 7.2 + pulse * 0.7:
					img.set_pixel(x, y, Color(edge.r, edge.g, edge.b, 0.56))
			elif elem == "fire":
				var flame := sin(ph * 4.0 + float(y) * 0.4) * 1.6
				if dy <= 2.0 + pulse * 0.3:
					img.set_pixel(x, y, hi)
				elif dy <= 4.6 + flame * 0.55:
					img.set_pixel(x, y, Color(1.0, 0.78, 0.20, 0.96))
				elif dy <= 7.2 + flame * 0.8:
					img.set_pixel(x, y, Color(0.98, 0.34, 0.10, 0.76))
			elif elem == "water":
				var foam := sin(ph * 5.0) * 1.2
				if dy <= 2.0 + foam * 0.3 or (absf(cy_off - helix * 0.7) < 1.1):
					img.set_pixel(x, y, Color(0.92, 0.99, 1.0, 0.98))
				elif dy <= 4.8 + foam * 0.5:
					img.set_pixel(x, y, Color(0.28, 0.80, 1.0, 0.94))
				elif dy <= 7.0 + foam * 0.7:
					img.set_pixel(x, y, Color(0.12, 0.48, 0.90, 0.68))
			else:
				if dy <= 2.0 + pulse * 0.25:
					img.set_pixel(x, y, hi)
				elif dy <= 4.6 + pulse * 0.55:
					img.set_pixel(x, y, Color(mid.r, mid.g, mid.b, 0.94))
				elif dy <= 6.8 + pulse * 0.8:
					img.set_pixel(x, y, Color(edge.r, edge.g, edge.b, 0.62))
				elif dy <= 8.0 + pulse and (x + y) % 3 == 0:
					img.set_pixel(x, y, Color(hi.r, hi.g, hi.b, 0.74))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_slash_texture(col: Color, element_type: String = "", move_id: String = "") -> ImageTexture:
	var elem := _resolve_element(col, element_type)
	var mid_l := move_id.strip_edges().to_lower()
	var style := "blade"
	if mid_l in ["bite", "crunch", "fire_fang", "bug_bite", "fossil_clamp", "deluge_fang", "extinction_fang"]:
		style = "fangs"
	elif mid_l in ["x_scissor", "bone_sabre_cleave", "sap_scythe", "spacial_rend", "cross_chop"]:
		style = "cross"
	elif mid_l in ["scratch", "dragon_claw", "shadow_claw", "slash"]:
		style = "claws"
	var key := _cache_key("slash_" + elem + "_" + style, col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture

	var sz := 40
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.99, 0.90, 1.0)
	var mid := col.lightened(0.24)
	mid.a = 1.0
	var dark := col.darkened(0.55)
	dark.a = 0.95

	if style == "fangs":
		# Crisp upper & lower snapping elemental pixel jaws!
		for row_sign in [-1, 1]:
			for tooth_i in range(4):
				var tx := 8 + tooth_i * 7
				var tooth_h := 9 if (tooth_i == 0 or tooth_i == 3) else 6
				for dy_i in range(tooth_h):
					var half_w := int(round(lerpf(2.8, 0.2, float(dy_i) / float(tooth_h))))
					var py := (7 + dy_i) if row_sign < 0 else (sz - 8 - dy_i)
					for dx_i in range(-half_w, half_w + 1):
						var px := tx + dx_i
						var is_tip := dy_i >= tooth_h - 2
						_set_px_safe(img, px, py, hi if (is_tip or dx_i == 0) else mid)
		# Bright chomp flash horizontal slit across center
		for x in range(6, sz - 6):
			_set_px_safe(img, x, 20, hi)
			if x >= 10 and x <= sz - 10:
				_set_px_safe(img, x, 19, Color(mid.r, mid.g, mid.b, 0.85))
				_set_px_safe(img, x, 21, Color(mid.r, mid.g, mid.b, 0.85))
		_apply_pixel_outline(img, dark)
	elif style == "cross":
		# Twin glowing intersecting pixel X-cleave arcs!
		for y in range(sz):
			for x in range(sz):
				var fx := float(x) - 19.5
				var fy := float(y) - 19.5
				var d_a := absf(fx - fy) / 1.414
				var d_b := absf(fx + fy) / 1.414
				var r := sqrt(fx * fx + fy * fy)
				if r > 18.0:
					continue
				var taper := clampf(1.0 - r / 18.5, 0.15, 1.0)
				var w_core := 2.2 * taper
				var w_mid := 4.4 * taper
				var dmin := minf(d_a, d_b)
				if dmin <= w_core:
					img.set_pixel(x, y, hi)
				elif dmin <= w_mid:
					img.set_pixel(x, y, Color(mid.r, mid.g, mid.b, 0.95))
				elif dmin <= w_mid + 1.4:
					img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.72))
		_apply_pixel_outline(img, dark)
	elif style == "claws":
		# 3 parallel sweeping razor claw gashes with luminous tips!
		for claw_i in range(-1, 2):
			var off := float(claw_i) * 6.5
			for t_i in range(44):
				var u := float(t_i) / 43.0
				var px_f := lerpf(6.0, 33.0, u) + sin(u * PI) * 4.5 + off * 0.45
				var py_f := lerpf(32.0, 7.0, u) + off * 0.75
				var rad := sin(u * PI) * 2.4 + 0.5
				for oy in range(-3, 4):
					for ox in range(-3, 4):
						var dd := sqrt(float(ox * ox + oy * oy))
						if dd <= rad:
							var c := hi if dd <= rad * 0.48 else Color(mid.r, mid.g, mid.b, 0.94)
							_set_px_safe(img, int(round(px_f)) + ox, int(round(py_f)) + oy, c)
		_apply_pixel_outline(img, dark)
	else:
		# Tapered 3-tone curved crescent blade slash with crisp outline & edge glints
		for y in range(sz):
			for x in range(sz):
				var fx := float(x) - 15.0
				var fy := float(y) - 20.0
				var r_outer := sqrt(fx * fx + fy * fy)
				var r_inner := sqrt((fx + 6.8) * (fx + 6.8) + fy * fy)
				if fx > -3.0 and r_outer <= 18.0 and r_inner >= 13.8:
					if r_outer >= 15.5:
						img.set_pixel(x, y, hi)
					elif r_outer >= 13.4:
						img.set_pixel(x, y, Color(mid.r, mid.g, mid.b, 0.96))
					else:
						img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.78))
		_apply_pixel_outline(img, dark)

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_spread_ring_texture(col: Color, element_type: String = "", move_id: String = "") -> ImageTexture:
	var elem := _resolve_element(col, element_type)
	var is_sound := move_id.strip_edges().to_lower() in ["hyper_voice", "bug_buzz", "disarming_voice", "relic_song", "perish_song", "roar", "screech", "harmonic_gale"]
	var tag := "sound" if is_sound else elem
	var key := _cache_key("spread_" + tag, col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture

	var sz := 72
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.98, 0.88, 0.96)
	var half := float(sz) * 0.5 - 0.5
	var norm_r := float(sz) * 0.46
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - half) / norm_r
			var dy := (float(y) - half) / norm_r
			var d := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			if is_sound:
				# Crisp triple concentric acoustic pressure ripples
				if absf(d - 0.92) <= 0.055 or absf(d - 0.68) <= 0.045 or absf(d - 0.44) <= 0.040:
					var alpha := 0.96 if d > 0.80 else (0.78 if d > 0.58 else 0.58)
					img.set_pixel(x, y, Color(hi.r, hi.g, hi.b, alpha) if absf(d - 0.92) <= 0.025 else Color(col.r, col.g, col.b, alpha))
			elif elem in ["ground", "rock"]:
				# Jagged tectonic fault-line shock ring with radial quake fissures
				var jag := sin(ang * 10.0) * 0.065 + cos(ang * 6.0) * 0.035
				var rd := d + jag
				var fissure := absf(fmod(absf(ang), PI / 4.0) - PI / 8.0) < 0.055 and d >= 0.40 and d <= 0.94
				if fissure:
					img.set_pixel(x, y, Color(0.20, 0.14, 0.08, 0.92))
				elif rd >= 0.80 and rd <= 0.96:
					img.set_pixel(x, y, hi if rd >= 0.89 else Color(col.r, col.g, col.b, 0.94))
				elif rd >= 0.62 and rd < 0.80:
					img.set_pixel(x, y, Color(col.darkened(0.24).r, col.darkened(0.24).g, col.darkened(0.24).b, 0.52))
			elif elem == "ice":
				# Hexagonal frost-crystal snowflake shockwave ring
				var hex_jag := cos(ang * 6.0) * 0.085
				var rd := d - hex_jag
				var spoke := absf(fmod(absf(ang), PI / 3.0) - PI / 6.0) < 0.05 and d >= 0.35 and d <= 0.92
				if spoke or (rd >= 0.82 and rd <= 0.93):
					img.set_pixel(x, y, Color(0.94, 0.99, 1.0, 0.96) if (rd >= 0.88 or spoke) else Color(col.r, col.g, col.b, 0.92))
				elif rd >= 0.65 and rd < 0.82:
					img.set_pixel(x, y, Color(0.45, 0.88, 1.0, 0.38))
			elif elem == "electric":
				# Forked lightning shock ring with crackling spikes
				var bolt := absf(sin(ang * 8.0)) * 0.10
				var rd := d - bolt
				if rd >= 0.80 and rd <= 0.94:
					img.set_pixel(x, y, Color(1.0, 0.99, 0.80, 0.98) if rd >= 0.88 else Color(1.0, 0.88, 0.22, 0.94))
				elif rd >= 0.66 and rd < 0.80 and (x + y) % 2 == 0:
					img.set_pixel(x, y, Color(1.0, 0.84, 0.20, 0.50))
			elif elem in ["psychic", "fairy", "ghost", "dark"]:
				# Sacred arcane rune ring with 8-point celestial notches
				var notch := absf(fmod(absf(ang), PI / 4.0) - PI / 8.0) < 0.08
				if (d >= 0.84 and d <= 0.95) or (d >= 0.56 and d <= 0.64 and notch):
					img.set_pixel(x, y, hi if d >= 0.90 else Color(col.r, col.g, col.b, 0.92))
				elif d >= 0.66 and d < 0.84:
					var a := clampf((d - 0.66) / 0.18, 0.0, 1.0) * 0.42
					img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
			else:
				var jag := sin(ang * 12.0) * 0.052
				var rd := d + jag
				if rd >= 0.80 and rd <= 0.95:
					img.set_pixel(x, y, hi if rd >= 0.88 else Color(col.r, col.g, col.b, 0.92))
				elif rd >= 0.64 and rd < 0.80:
					var a := clampf((rd - 0.64) / 0.16, 0.0, 1.0) * 0.45
					img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
				elif rd >= 0.42 and rd <= 0.48 and (x + y) % 2 == 0:
					img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.50))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_hit_burst_texture(col: Color, element_type: String = "") -> ImageTexture:
	var elem := _resolve_element(col, element_type)
	var key := _cache_key("burst_" + elem, col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var sz := 36
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.99, 0.90, 1.0)
	var mid := col.lightened(0.26)
	var rays := 6.0 if elem == "ice" else (8.0 if elem == "electric" else (5.0 if elem in ["fire", "fairy"] else 4.0))
	var half := float(sz) * 0.5 - 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := float(x) - half
			var dy := float(y) - half
			var d := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var star_r := 7.4 + pow(maxf(0.0, cos(ang * rays)), 2.0) * 9.8
			if d <= 4.4:
				img.set_pixel(x, y, hi)
			elif d <= star_r * 0.72:
				img.set_pixel(x, y, Color(mid.r, mid.g, mid.b, 0.96))
			elif d <= star_r:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.86))
	_apply_pixel_outline(img, Color(col.darkened(0.68).r, col.darkened(0.68).g, col.darkened(0.68).b, 0.78))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_spark_particle_texture(col: Color, element_type: String = "") -> ImageTexture:
	## Crisp 8x8 element-themed nearest-neighbor pixel spark sprites (eliminates flat untextured squares!).
	var elem := _resolve_element(col, element_type)
	var key := _cache_key("spark_" + elem, col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.99, 0.90, 1.0)
	var mid := col.lightened(0.24)
	mid.a = 1.0
	var dark := col.darkened(0.38)
	dark.a = 0.96
	match elem:
		"water", "poison":
			# Glossy pixel droplet
			for p in [Vector2i(3, 1), Vector2i(4, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4), Vector2i(3, 5), Vector2i(4, 5)]:
				img.set_pixel(p.x, p.y, mid)
			img.set_pixel(3, 2, hi)
			img.set_pixel(3, 3, hi)
		"grass", "bug":
			# Tiny pixel leaf
			for p in [Vector2i(5, 1), Vector2i(4, 2), Vector2i(5, 2), Vector2i(3, 3), Vector2i(4, 3), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4), Vector2i(2, 5), Vector2i(3, 5), Vector2i(1, 6)]:
				img.set_pixel(p.x, p.y, mid)
			img.set_pixel(4, 2, hi)
			img.set_pixel(3, 4, hi)
		"electric":
			# Tiny jagged pixel zap bolt
			for p in [Vector2i(4, 0), Vector2i(3, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(4, 3), Vector2i(3, 4), Vector2i(2, 5), Vector2i(3, 6)]:
				img.set_pixel(p.x, p.y, hi if p.y == 2 else mid)
		"rock", "ground", "steel":
			# Faceted pixel stone/metal shard
			for p in [Vector2i(3, 1), Vector2i(4, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(3, 4), Vector2i(4, 4), Vector2i(3, 5)]:
				img.set_pixel(p.x, p.y, hi if p.y <= 2 and p.x <= 3 else (dark if p.y >= 4 else mid))
		_:
			# Crisp 4-point pixel diamond sparkle star (Fire embers, Ice snowflakes, Fairy/Psychic/Dragon/Normal)
			for p in [Vector2i(3, 0), Vector2i(4, 0), Vector2i(3, 7), Vector2i(4, 7), Vector2i(0, 3), Vector2i(0, 4), Vector2i(7, 3), Vector2i(7, 4)]:
				img.set_pixel(p.x, p.y, Color(mid.r, mid.g, mid.b, 0.72))
			for p in [Vector2i(3, 1), Vector2i(4, 1), Vector2i(3, 6), Vector2i(4, 6), Vector2i(1, 3), Vector2i(1, 4), Vector2i(6, 3), Vector2i(6, 4), Vector2i(2, 2), Vector2i(5, 2), Vector2i(2, 5), Vector2i(5, 5)]:
				img.set_pixel(p.x, p.y, mid)
			for p in [Vector2i(3, 2), Vector2i(4, 2), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4), Vector2i(3, 5), Vector2i(4, 5)]:
				img.set_pixel(p.x, p.y, hi)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_telegraph_disc_texture(is_rim: bool) -> ImageTexture:
	var key := "telegraph_disc_rim" if is_rim else "telegraph_disc_fill"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var dist := Vector2(x - 31.5, y - 31.5).length()
			if dist >= 31.0 or (is_rim and dist < 27.0):
				continue
			var alpha := 1.0 if is_rim else (0.75 if (x + y) % 8 < 3 else 0.44)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_recall_beam_texture(is_recall: bool) -> ImageTexture:
	var key := "pixel_recall" if is_recall else "pixel_sendout"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create_empty(32, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		var progress := float(y) / 63.0
		var half_width := roundi(lerpf(3.0, 15.0, progress if is_recall else 1.0 - progress))
		for x in range(16 - half_width, 16 + half_width):
			var core := 1.0 - absf(float(x) - 15.5) / float(half_width)
			var luminance := 1.0 if core > 0.72 else (0.8 if (x + y) % 7 < 3 else 0.6)
			var alpha := 1.0 if core > 0.3 else 0.58
			img.set_pixel(x, y, Color(luminance, luminance, luminance, alpha))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_ability_proc_style(ability_id: String) -> String:
	var ability := AbilityManager.get_ability_data(ability_id)
	match str(ability.get("category", "")):
		"weather_setter", "terrain_setter":
			return "field"
		"absorb":
			return "absorb"
		"weather_heal", "ow_weather_heal", "switch_out":
			return "restore"
		"switch_debuff", "trap":
			return "debuff"
		"immunity", "defense", "guard_reflect":
			return "brace"
		_:
			if ability_id in ["impact_horizon", "pressure", "unnerve"]:
				return "debuff"
			if ability_id == "shed_skin":
				return "restore"
			return "boost"


static func get_status_particle_texture(kind: String, col: Color) -> ImageTexture:
	## Crisp 12x12 pixel-art icons for Buffs (▲), Debuffs (▼), Heals (+), Hazards & Sonic Waves!
	var key := _cache_key("statpx_" + kind, col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.99, 0.90, 1.0)
	var mid := col.lightened(0.22)
	mid.a = 1.0
	var out := col.darkened(0.68)
	out.a = 0.96
	match kind:
		"buff_up":
			for y in range(2, 7):
				var half := y - 2
				for x in range(5 - half, 7 + half):
					_set_px_safe(img, x, y, hi if y <= 3 else mid)
			for y in range(7, 10):
				for x in range(4, 8):
					_set_px_safe(img, x, y, mid)
		"debuff_down":
			for y in range(2, 5):
				for x in range(4, 8):
					_set_px_safe(img, x, y, mid)
			for y in range(5, 10):
				var half := 9 - y
				for x in range(5 - half, 7 + half):
					_set_px_safe(img, x, y, hi if y >= 8 else mid)
		"heal_plus":
			for y in range(2, 10):
				for x in range(5, 7):
					_set_px_safe(img, x, y, hi if (y >= 4 and y <= 7) else mid)
			for y in range(5, 7):
				for x in range(2, 10):
					_set_px_safe(img, x, y, hi if (x >= 4 and x <= 7) else mid)
		"hazard_rock":
			for y in range(2, 10):
				var hw := 4 if (y >= 4 and y <= 7) else (3 if (y == 3 or y == 8) else 2)
				for x in range(6 - hw, 6 + hw):
					_set_px_safe(img, x, y, hi if (y <= 4 and x <= 5) else (col.darkened(0.25) if y >= 7 else col))
		"hazard_spike", "hazard_toxic":
			for y in range(2, 10):
				var hw := (y - 2) / 2
				for x in range(5 - hw, 7 + hw):
					_set_px_safe(img, x, y, hi if y <= 3 else mid)
		"hazard_web":
			for i in range(2, 10):
				_set_px_safe(img, i, 6, hi)
				_set_px_safe(img, 6, i, hi)
				_set_px_safe(img, i, i, mid)
				_set_px_safe(img, i, 11 - i, mid)
		_:
			# 4-point star sparkle
			for y in range(2, 10):
				_set_px_safe(img, 5, y, mid)
				_set_px_safe(img, 6, y, mid)
			for x in range(2, 10):
				_set_px_safe(img, x, 5, mid)
				_set_px_safe(img, x, 6, mid)
			for p in [Vector2i(5, 5), Vector2i(6, 5), Vector2i(5, 6), Vector2i(6, 6)]:
				img.set_pixel(p.x, p.y, hi)
	_apply_pixel_outline(img, out)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_guard_hex_texture(is_player: bool) -> ImageTexture:
	var key := "guard_hex_p" if is_player else "guard_hex_e"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var sz := 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rim := Color(0.32, 0.92, 1.0, 0.92) if is_player else Color(1.0, 0.76, 0.28, 0.92)
	var fill := Color(0.18, 0.78, 0.96, 0.16) if is_player else Color(0.98, 0.62, 0.18, 0.16)
	var grid := Color(0.64, 0.98, 1.0, 0.42) if is_player else Color(1.0, 0.88, 0.48, 0.42)
	for y in range(sz):
		for x in range(sz):
			var dx := absf(float(x) - 23.5) / 21.0
			var dy := absf(float(y) - 23.5) / 21.0
			# Crisp hexagonal shield distance metric
			var hex_d := maxf(dx, dx * 0.5 + dy * 0.866)
			if hex_d > 0.98:
				continue
			if hex_d >= 0.87:
				img.set_pixel(x, y, rim)
			else:
				# Crisp interior pixel hex-lattice pattern (transparent center so creature is 100% readable!)
				var gx := (x + (4 if (y / 8) % 2 == 1 else 0)) % 8
				var gy := y % 8
				var is_hex_line := (gx == 0 or gy == 0) and hex_d > 0.42
				img.set_pixel(x, y, grid if is_hex_line else fill)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_bw2_turf_texture(preset: String) -> ImageTexture:
	## PB Ranked Tactical Prehistoric Stadium Turf (256x168, TEXTURE_FILTER_NEAREST):
	## Rich earth/basalt inner turf, clearly carved sandstone/basalt arena boundary ring,
	## subtle chalk center dividing line & geometrically round center battle medallion,
	## plus clean mossy/volcanic perimeter collar (zero neon grid lines!).
	var key := "stadium_turf_" + preset
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w := 256
	var h := 168
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Grounded Octopath / Pewter Gym earthy pixel palette (desaturated ~25% so sprites & VFX pop!)
	var turf_a := Color(0.55, 0.47, 0.37, 1.0)
	var turf_b := Color(0.49, 0.42, 0.33, 1.0)
	var turf_inner := Color(0.59, 0.51, 0.40, 1.0)
	var kerb_light := Color(0.68, 0.64, 0.55, 1.0)
	var kerb_mid := Color(0.54, 0.50, 0.43, 1.0)
	var kerb_dark := Color(0.28, 0.25, 0.21, 1.0)
	var line_chalk := Color(0.80, 0.76, 0.67, 1.0)
	var center_accent := Color(0.76, 0.56, 0.26, 1.0)
	var collar_col := Color(0.23, 0.33, 0.20, 0.94)
	var outer_shadow := Color(0.11, 0.16, 0.10, 0.78)

	if preset == "battle_caldera":
		turf_a = Color(0.28, 0.25, 0.25, 1.0)
		turf_b = Color(0.23, 0.20, 0.21, 1.0)
		turf_inner = Color(0.32, 0.28, 0.27, 1.0)
		kerb_light = Color(0.48, 0.42, 0.38, 1.0)
		kerb_mid = Color(0.36, 0.31, 0.29, 1.0)
		kerb_dark = Color(0.15, 0.12, 0.13, 1.0)
		line_chalk = Color(0.74, 0.52, 0.34, 1.0)
		center_accent = Color(0.86, 0.48, 0.20, 1.0)
		collar_col = Color(0.18, 0.14, 0.15, 0.94)
		outer_shadow = Color(0.09, 0.07, 0.08, 0.82)
	elif preset == "battle_citadel":
		turf_a = Color(0.22, 0.25, 0.32, 1.0)
		turf_b = Color(0.18, 0.21, 0.28, 1.0)
		turf_inner = Color(0.26, 0.30, 0.38, 1.0)
		kerb_light = Color(0.50, 0.56, 0.64, 1.0)
		kerb_mid = Color(0.36, 0.41, 0.49, 1.0)
		kerb_dark = Color(0.13, 0.16, 0.22, 1.0)
		line_chalk = Color(0.62, 0.74, 0.80, 1.0)
		center_accent = Color(0.34, 0.68, 0.78, 1.0)
		collar_col = Color(0.14, 0.17, 0.24, 0.94)
		outer_shadow = Color(0.08, 0.10, 0.14, 0.84)
	elif preset == "battle_basalt":
		turf_a = Color(0.47, 0.44, 0.38, 1.0)
		turf_b = Color(0.41, 0.38, 0.33, 1.0)
		turf_inner = Color(0.51, 0.48, 0.41, 1.0)
		kerb_light = Color(0.68, 0.64, 0.56, 1.0)
		kerb_mid = Color(0.52, 0.49, 0.43, 1.0)
		kerb_dark = Color(0.24, 0.22, 0.20, 1.0)
		line_chalk = Color(0.78, 0.75, 0.66, 1.0)
		center_accent = Color(0.78, 0.58, 0.26, 1.0)
		collar_col = Color(0.24, 0.33, 0.22, 0.92)
		outer_shadow = Color(0.12, 0.17, 0.11, 0.76)

	# World-space aspect matching 14.2m x 8.6m turf quad so center circle is geometrically round!
	var half_world_x := 7.1
	var half_world_z := 4.3
	var play_rx := 5.75
	var play_rz := 3.35

	for y in range(h):
		for x in range(w):
			var wx := ((float(x) + 0.5) / float(w) - 0.5) * (half_world_x * 2.0)
			var wz := ((float(y) + 0.5) / float(h) - 0.5) * (half_world_z * 2.0)

			# Normalized oval radius aligned 1:1 with PBRankedArenaEngine bounds
			var ex := wx / play_rx
			var ez := wz / play_rz
			var oval_d := sqrt(ex * ex + ez * ez)
			var ang := atan2(ez, ex)

			# Deterministic 16-bit pixel texture grain & subtle weathered stone pattern
			var n_hash := ((x * 73856093) ^ (y * 19349663)) & 255
			var grain := float(n_hash) / 255.0
			var coarse_hash := (((x / 4) * 83492791) ^ ((y / 4) * 297121507)) & 255
			var coarse := float(coarse_hash) / 255.0

			# Subtle natural edge wobble only on the outer grass/rubble collar
			var collar_wobble := sin(ang * 16.0) * 0.014 + cos(ang * 27.0) * 0.010
			var outer_d := oval_d + collar_wobble

			if outer_d > 1.155:
				continue

			# 1. Outer soft shadow & natural collar outside the carved stadium kerb
			if oval_d > 1.085:
				if outer_d > 1.125:
					img.set_pixel(x, y, Color(outer_shadow.r, outer_shadow.g, outer_shadow.b, outer_shadow.a * 0.58))
				else:
					var c_col := collar_col.lightened(0.08) if grain > 0.58 else collar_col
					if grain < 0.18:
						c_col = c_col.darkened(0.18)
					img.set_pixel(x, y, c_col)
				continue

			# 2. Clearly Defined Carved Stone / Painted Stadium Boundary Kerb (1.00 .. 1.085)
			if oval_d >= 0.995:
				var seg_phase := fmod(absf(ang) * 7.64, 1.0) # ~24 carved curb blocks around the perimeter
				var is_joint := seg_phase < 0.055 or seg_phase > 0.945
				var k_col := kerb_mid
				if oval_d > 1.068:
					k_col = kerb_dark # Crisp outer shadow rim
				elif oval_d < 1.012:
					k_col = kerb_dark.lerp(kerb_mid, 0.35) # Inner lip
				elif oval_d < 1.040:
					k_col = kerb_light if (wz < 0.8 or grain > 0.45) else kerb_mid
				else:
					k_col = kerb_mid if grain > 0.35 else kerb_mid.darkened(0.12)
				if is_joint:
					k_col = kerb_dark.lerp(k_col, 0.25)
				# Subtle warm amber/chalk boundary stripe inset along the kerb
				if oval_d >= 1.022 and oval_d <= 1.036 and not is_joint:
					k_col = k_col.lerp(line_chalk, 0.42)
				img.set_pixel(x, y, k_col)
				continue

			# 3. Clean, Playable Inner Stadium Turf (oval_d < 0.995)
			var col := turf_inner if (oval_d < 0.52 and coarse > 0.42) else (turf_a if grain > 0.44 else turf_b)
			if coarse < 0.22:
				col = col.darkened(0.05)
			elif coarse > 0.82:
				col = col.lightened(0.05)
			if grain < 0.045:
				col = col.darkened(0.14) # Subtle tiny pebbles
			elif grain > 0.96:
				col = col.lightened(0.10)

			# Subtle inner shadow hugging the carved stone kerb
			if oval_d > 0.945:
				col = col.darkened(0.16 * clampf((oval_d - 0.945) / 0.05, 0.0, 1.0))

			# Crisp painted inner boundary chalk line just inside the stone kerb
			if oval_d >= 0.918 and oval_d <= 0.942:
				var wear := 0.58 if grain > 0.22 else 0.30
				col = col.lerp(line_chalk, wear)

			# Geometrically circular center battle ring & classic Amber-Orb medallion (r_m in meters!)
			var r_m := sqrt(wx * wx + wz * wz)
			# Center vertical dividing line (stops cleanly outside center circle & inside chalk boundary)
			if absf(wx) <= 0.075 and r_m > 1.38 and oval_d < 0.925:
				var l_wear := 0.50 if grain > 0.20 else 0.26
				col = col.lerp(line_chalk, l_wear)

			# Outer center circle ring (r = 1.32m)
			if absf(r_m - 1.32) <= 0.072:
				var c_wear := 0.54 if grain > 0.18 else 0.28
				col = col.lerp(line_chalk, c_wear)
			# Subtle Poké-Amber Orb horizontal bisect inside center circle
			elif r_m < 1.26 and r_m > 0.36 and absf(wz) <= 0.058:
				col = col.lerp(line_chalk, 0.34)
			# Inner Orb core ring (r = 0.34m) with subtle warm Amber-Epoch tint
			elif absf(r_m - 0.34) <= 0.058:
				col = col.lerp(center_accent, 0.52)
			elif r_m < 0.28:
				col = col.lerp(center_accent, 0.18)

			# Subtle left/right side-court spawn arcs (classic stadium tactical reference!)
			if absf(wx + 3.6) <= 0.055 and absf(wz) <= 1.25 and oval_d < 0.88:
				col = col.lerp(line_chalk, 0.24)
			elif absf(wx - 3.6) <= 0.055 and absf(wz) <= 1.25 and oval_d < 0.88:
				col = col.lerp(line_chalk, 0.24)

			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func spawn_pixel_spark_particles(parent: Node3D, pos: Vector3, col: Color, count: int = 12, element_type: String = "") -> CPUParticles3D:
	## Crisp element-shaped 8x8 pixel spark burst (TEXTURE_FILTER_NEAREST) — zero flat squares or blurry blobs!
	var p := CPUParticles3D.new()
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = count
	p.lifetime = 0.40
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 115.0
	p.gravity = Vector3(0.0, -4.5, 0.0)
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.9
	p.scale_amount_min = 0.75
	p.scale_amount_max = 1.35
	var qm := QuadMesh.new()
	qm.size = Vector2(0.20, 0.20)
	var stex := get_spark_particle_texture(col, element_type)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = stex
	mat.albedo_color = Color.WHITE
	mat.emission_enabled = true
	mat.emission_texture = stex
	mat.emission_energy_multiplier = 1.35
	qm.material = mat
	p.mesh = qm
	parent.add_child(p)
	return p
