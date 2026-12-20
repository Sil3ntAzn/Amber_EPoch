class_name PixelBattleVFX
extends RefCounted

## Crisp 16-bit Pokémon Black 2 & White 2 Pixel-Art Battle VFX & Turf Generator.
## Produces cached TEXTURE_FILTER_NEAREST billboard sprites & pixel spark bursts
## replacing all raw 3D spheres, cylinders, and bubble domes in HD2DBattleStage.

static var _tex_cache: Dictionary = {}


static func clear_cache() -> void:
	_tex_cache.clear()


static func _cache_key(prefix: String, col: Color) -> String:
	return "%s_%02x%02x%02x" % [prefix, int(col.r * 255.0), int(col.g * 255.0), int(col.b * 255.0)]


static func _classify_element(col: Color) -> String:
	# Detect Fire / Water / Grass / Electric cleanly from attack color
	if col.r > 0.78 and col.g < 0.62 and col.b < 0.35:
		return "fire"
	if col.b > 0.72 and col.r < 0.45:
		return "water"
	if col.g > 0.66 and col.r < 0.48 and col.b < 0.52:
		return "grass"
	if col.r > 0.80 and col.g > 0.70 and col.b < 0.38:
		return "electric"
	return "energy"


static func get_projectile_texture(col: Color) -> ImageTexture:
	var elem := _classify_element(col)
	var key := _cache_key("proj_" + elem, col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture

	var w := 32
	var h := 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var core_hi := Color(1.0, 0.98, 0.88, 1.0)
	var mid := col.lightened(0.18)
	mid.a = 1.0
	var dark := col.darkened(0.36)
	dark.a = 1.0
	var outline := col.darkened(0.68)
	outline.a = 0.96

	var cx := 21.0
	var cy := 12.0

	match elem:
		"fire":
			# Crisp BW2 jagged fireball comet with white-gold heart, flame tongues & trailing embers!
			for y in range(h):
				for x in range(w):
					var dx := (float(x) - cx)
					var dy := (float(y) - cy)
					var d := sqrt(dx * dx * 1.15 + dy * dy * 1.35)
					var tail_t := clampf((cx - float(x)) / 18.0, 0.0, 1.0)
					var flame_wave := sin(float(x) * 0.65 + float(y) * 0.45) * 1.7 + cos(float(y) * 0.9) * 1.2
					var tail_half_h := maxf(0.0, (1.0 - tail_t * 0.88) * 7.2 + flame_wave * tail_t)
					if d < 3.6:
						img.set_pixel(x, y, core_hi)
					elif d < 6.4 + sin(atan2(dy, dx) * 5.0) * 1.1:
						img.set_pixel(x, y, Color(1.0, 0.80, 0.22, 1.0))
					elif d < 8.6 + sin(atan2(dy, dx) * 7.0) * 1.5:
						img.set_pixel(x, y, Color(0.98, 0.36, 0.12, 1.0))
					elif x < int(cx) and x >= 3 and absf(dy) < tail_half_h:
						if absf(dy) < tail_half_h * 0.38 and tail_t < 0.65:
							img.set_pixel(x, y, Color(1.0, 0.86, 0.30, 0.95))
						elif absf(dy) < tail_half_h * 0.72:
							img.set_pixel(x, y, Color(0.98, 0.40, 0.14, 0.88))
						else:
							img.set_pixel(x, y, Color(0.74, 0.16, 0.08, 0.78))
			# Crisp trailing spark pixels
			for sp in [Vector2i(2, 9), Vector2i(4, 16), Vector2i(7, 5), Vector2i(9, 19), Vector2i(13, 3), Vector2i(14, 21)]:
				img.set_pixel(sp.x, sp.y, Color(1.0, 0.84, 0.32, 0.95))
		"water":
			# Sparkling pixel water jet crest with white seafoam highlights & droplets!
			for y in range(h):
				for x in range(w):
					var dx := float(x) - cx
					var dy := float(y) - cy
					var d := sqrt(dx * dx * 1.05 + dy * dy * 1.45)
					var tail_t := clampf((cx - float(x)) / 18.0, 0.0, 1.0)
					var ripple := sin(float(x) * 0.7) * 1.4
					var tail_h := maxf(0.0, (1.0 - tail_t * 0.85) * 6.5 + ripple * tail_t)
					if d < 3.4:
						img.set_pixel(x, y, Color(0.92, 0.98, 1.0, 1.0))
					elif d < 6.4:
						img.set_pixel(x, y, Color(0.32, 0.82, 1.0, 1.0))
					elif d < 8.4:
						img.set_pixel(x, y, Color(0.12, 0.46, 0.88, 0.95))
					elif x < int(cx) and x >= 3 and absf(dy) < tail_h:
						img.set_pixel(x, y, Color(0.42, 0.88, 1.0, 0.88) if absf(dy) < tail_h * 0.45 else Color(0.16, 0.56, 0.94, 0.76))
			for sp in [Vector2i(3, 8), Vector2i(6, 17), Vector2i(10, 5), Vector2i(13, 19), Vector2i(18, 4)]:
				img.set_pixel(sp.x, sp.y, Color(0.88, 0.98, 1.0, 0.95))
		"grass":
			# Crisp razor pixel leaf cluster with lime veins & dark emerald outline
			for y in range(h):
				for x in range(w):
					var dx := float(x) - 16.0
					var dy := float(y) - 12.0
					var d := sqrt(dx * dx * 0.55 + dy * dy * 1.75)
					if d < 6.8:
						if absf(dy) < 1.1 and dx > -6.0 and dx < 8.0:
							img.set_pixel(x, y, Color(0.82, 1.0, 0.58, 1.0))
						elif d < 4.8:
							img.set_pixel(x, y, Color(0.32, 0.88, 0.36, 1.0))
						elif d < 6.0:
							img.set_pixel(x, y, Color(0.14, 0.62, 0.24, 1.0))
						else:
							img.set_pixel(x, y, Color(0.06, 0.28, 0.12, 1.0))
		"electric":
			# Jagged pixel lightning orb & zig-zag bolts
			for y in range(h):
				for x in range(w):
					var dx := float(x) - cx
					var dy := float(y) - cy
					var d := sqrt(dx * dx + dy * dy)
					if d < 3.5:
						img.set_pixel(x, y, Color(1.0, 1.0, 0.92, 1.0))
					elif d < 6.2:
						img.set_pixel(x, y, Color(1.0, 0.92, 0.24, 1.0))
					elif x < int(cx) and x >= 3:
						var zig := sin(float(x) * 0.95) * 3.8
						if absf(dy - zig) < 1.6:
							img.set_pixel(x, y, Color(1.0, 0.96, 0.44, 0.96))
						elif absf(dy - zig) < 2.8:
							img.set_pixel(x, y, Color(0.94, 0.68, 0.10, 0.82))
		_:
			# Crisp multi-band elemental pixel comet
			for y in range(h):
				for x in range(w):
					var dx := float(x) - cx
					var dy := float(y) - cy
					var d := sqrt(dx * dx + dy * dy)
					var tail_t := clampf((cx - float(x)) / 18.0, 0.0, 1.0)
					var tail_h := maxf(0.0, (1.0 - tail_t * 0.90) * 6.0)
					if d < 3.4:
						img.set_pixel(x, y, core_hi)
					elif d < 6.0:
						img.set_pixel(x, y, mid)
					elif d < 7.6:
						img.set_pixel(x, y, dark)
					elif d < 8.4:
						img.set_pixel(x, y, outline)
					elif x < int(cx) and x >= 4 and absf(dy) < tail_h:
						img.set_pixel(x, y, Color(mid.r, mid.g, mid.b, (1.0 - tail_t) * 0.85))

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_beam_texture(col: Color) -> ImageTexture:
	var key := _cache_key("beam", col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w := 48
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.99, 0.92, 1.0)
	var mid := col.lightened(0.24)
	var edge := col.darkened(0.18)
	for x in range(w):
		var pulse := sin(float(x) * 0.55) * 1.15
		for y in range(h):
			var dy := absf(float(y) - 7.5)
			if dy <= 1.8 + pulse * 0.25:
				img.set_pixel(x, y, hi)
			elif dy <= 4.0 + pulse * 0.55:
				img.set_pixel(x, y, Color(mid.r, mid.g, mid.b, 0.94))
			elif dy <= 5.8 + pulse * 0.8:
				img.set_pixel(x, y, Color(edge.r, edge.g, edge.b, 0.62))
			elif dy <= 6.8 + pulse and (x + y) % 3 == 0:
				img.set_pixel(x, y, Color(hi.r, hi.g, hi.b, 0.72))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_slash_texture(col: Color) -> ImageTexture:
	var key := _cache_key("slash", col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.98, 0.90, 1.0)
	var mid := col.lightened(0.22)
	for y in range(sz):
		for x in range(sz):
			var fx := float(x) - 12.0
			var fy := float(y) - 16.0
			var r_outer := sqrt(fx * fx + fy * fy)
			var r_inner := sqrt((fx + 5.5) * (fx + 5.5) + fy * fy)
			if fx > -2.0 and r_outer <= 14.5 and r_inner >= 11.2:
				if r_outer >= 12.2:
					img.set_pixel(x, y, hi)
				elif r_outer >= 10.5:
					img.set_pixel(x, y, Color(mid.r, mid.g, mid.b, 0.95))
				else:
					img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.72))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_spread_ring_texture(col: Color) -> ImageTexture:
	var key := _cache_key("spread", col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.97, 0.86, 0.95)
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - 31.5) / 30.0
			var dy := (float(y) - 31.5) / 30.0
			var d := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var jag := sin(ang * 12.0) * 0.045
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


static func get_hit_burst_texture(col: Color) -> ImageTexture:
	var key := _cache_key("burst", col)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color(1.0, 0.99, 0.90, 1.0)
	for y in range(sz):
		for x in range(sz):
			var dx := float(x) - 15.5
			var dy := float(y) - 15.5
			var d := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var star_r := 7.0 + pow(maxf(0.0, cos(ang * 4.0)), 2.0) * 8.5
			if d <= 4.2:
				img.set_pixel(x, y, hi)
			elif d <= star_r * 0.72:
				img.set_pixel(x, y, Color(col.lightened(0.25).r, col.lightened(0.25).g, col.lightened(0.25).b, 0.96))
			elif d <= star_r:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.82))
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


static func spawn_pixel_spark_particles(parent: Node3D, pos: Vector3, col: Color, count: int = 12) -> CPUParticles3D:
	## Crisp tiny square pixel spark burst (TEXTURE_FILTER_NEAREST) — zero blurry blobs!
	var p := CPUParticles3D.new()
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = count
	p.lifetime = 0.36
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 115.0
	p.gravity = Vector3(0.0, -4.5, 0.0)
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.8
	var qm := QuadMesh.new()
	qm.size = Vector2(0.12, 0.12)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col.lightened(0.30)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.6
	qm.material = mat
	p.mesh = qm
	parent.add_child(p)
	return p
