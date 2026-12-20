class_name Pixel3DMaterials
extends RefCounted

## Procedural 32x32 Gen 5 / HD-2D Pixel-Art 3D Surface Material & Prop Texture Library
## (res://scripts/hd2d/pixel_3d_materials.gd).
##
## Eliminates smooth untextured 3D primitives across all Landmark & POI stages:
##  - Hand-crafted procedural 32x32 nearest-neighbor surface ImageTextures (zero mipmaps)
##  - Stepped cel-shaded lighting (`DIFFUSE_TOON` + `SPECULAR_TOON`, `roughness = 1.0`,
##    `metallic = 0.0`, except brushed bronze with stepped toon catchlights)
##  - Crisp pixel-art billboard Sprite3D textures (flames, feast platters, wooden mugs,
##    prehistoric conifer canopies) replacing smooth 3D cones & placeholders!

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


static func clear_caches() -> void:
	_tex_cache.clear()
	_mat_cache.clear()


# ==============================================================================
# PUBLIC MATERIAL API (STEPPED CEL-SHADED, TEXTURE_FILTER_NEAREST)
# ==============================================================================

static func get_surface_texture(preset_id: String) -> ImageTexture:
	var key := preset_id.strip_edges().to_lower()
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var tex: ImageTexture = null
	match key:
		"slate_cracked_tiles":
			tex = _build_slate_cracked_tiles()
		"obsidian_chasm_tiles":
			tex = _build_obsidian_chasm_tiles()
		"crystal_faceted_cyan":
			tex = _build_crystal_faceted(Color("#1A5B82"), Color("#32A6D8"), Color("#78F2FF"), Color("#E6FFFF"))
		"crystal_faceted_amber":
			tex = _build_crystal_faceted(Color("#7C4410"), Color("#D68222"), Color("#FFCA54"), Color("#FFF6C4"))
		"bronze_riveted_band":
			tex = _build_bronze_riveted_band()
		"iron_riveted_plate":
			tex = _build_iron_riveted_plate()
		"boulder_magnetic_basalt":
			tex = _build_boulder_magnetic_basalt()
		"limestone_mossy_pillar":
			tex = _build_limestone_mossy_pillar()
		"limestone_floor_tiles":
			tex = _build_limestone_floor_tiles()
		"astrolabe_bronze_engraved":
			tex = _build_astrolabe_bronze_engraved()
		"star_chart_floor":
			tex = _build_star_chart_floor()
		"wood_plank_grain":
			tex = _build_wood_plank_grain()
		"hearth_stone_masonry":
			tex = _build_hearth_stone_masonry()
		"hearth_dark_soot":
			tex = _build_hearth_dark_soot()
		"woven_runner_rug":
			tex = _build_woven_runner_rug()
		"bark_pixel_trunk":
			tex = _build_bark_pixel_trunk()
		"basalt_mossy_cliff":
			tex = _build_basalt_mossy_cliff()
		"pixel_clouds_band":
			tex = _build_pixel_clouds_band()
		"meteorite_cosmic_rock":
			tex = _build_meteorite_cosmic_rock()
		_:
			tex = _build_slate_cracked_tiles()
	_tex_cache[key] = tex
	return tex


static func get_material(
	preset_id: String,
	tint: Color = Color.WHITE,
	uv_scale: Vector3 = Vector3.ONE,
	is_brushed_metal: bool = false,
	emissive: Color = Color(0, 0, 0, 0),
	emissive_energy: float = 0.0,
	triplanar: bool = false
) -> StandardMaterial3D:
	var key := "px|%s|%s|%s|%d|%s|%.2f|%d" % [
		preset_id,
		tint.to_html(),
		str(uv_scale),
		1 if is_brushed_metal else 0,
		emissive.to_html(),
		emissive_energy,
		1 if triplanar else 0,
	]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = get_surface_texture(preset_id)
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	if triplanar:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = false

	# Stepped cel-shaded lighting (kills smooth plastic specular!)
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	if is_brushed_metal:
		mat.roughness = 0.66
		mat.metallic = 0.22
	else:
		mat.roughness = 1.0
		mat.metallic = 0.0

	if emissive_energy > 0.001:
		mat.emission_enabled = true
		mat.emission = emissive
		mat.emission_energy_multiplier = emissive_energy

	_mat_cache[key] = mat
	return mat


static func apply_cel_defaults(mat: StandardMaterial3D, is_brushed_metal: bool = false) -> StandardMaterial3D:
	## Applies uniform Gen 5 / HD-2D cel-shaded & nearest-neighbor settings to any StandardMaterial3D.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	if is_brushed_metal:
		mat.roughness = 0.66
		mat.metallic = 0.22
	else:
		mat.roughness = 1.0
		mat.metallic = 0.0
	return mat


# ==============================================================================
# PIXEL-ART BILLBOARD PROP TEXTURES (FLAMES, FOOD, MUGS, TREE CANOPIES)
# ==============================================================================

static func get_pixel_flame_tex(tint_col: Color = Color("#FF8822")) -> ImageTexture:
	var key := "prop_flame_%s" % tint_col.to_html(false)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w := 16
	var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := tint_col.darkened(0.68)
	outline.a = 1.0
	var outer := tint_col.darkened(0.18)
	outer.a = 1.0
	var mid := tint_col.lightened(0.28)
	mid.a = 1.0
	var core := tint_col.lerp(Color("#FFF8D2"), 0.78)
	core.a = 1.0
	var rows: Array[String] = [
		".......S........",
		"................",
		"......O...S.....",
		".....OAO........",
		".....OAO...O....",
		"....OAMAO.OAO...",
		"....OAMAO.OAO...",
		"...OAMMAOOAO....",
		"...OAMMMAAO.....",
		"..OAMCMMMAO.....",
		"..OAMCCMMAO.....",
		"..OAMCCCMMAO....",
		".OAMCCCCCMMAO...",
		".OAMCCCCCMMAO...",
		".OAMCCCCCMMAO...",
		".OAMMCCCCMMAO...",
		"..OAMMCCMMMAO...",
		"..OAMMMMMMAO....",
		"...OAMMMMAO.....",
		"....OAAAAO......",
		".....OOOO.......",
		"................",
	]
	for y in range(mini(h, rows.size())):
		var row := rows[y]
		for x in range(mini(w, row.length())):
			var ch := row[x]
			if ch == "O":
				img.set_pixel(x, y, outline)
			elif ch == "A":
				img.set_pixel(x, y, outer)
			elif ch == "M":
				img.set_pixel(x, y, mid)
			elif ch == "C":
				img.set_pixel(x, y, core)
			elif ch == "S":
				img.set_pixel(x, y, core)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_feast_platter_tex(variant: int = 0) -> ImageTexture:
	var v := posmod(variant, 3)
	var key := "prop_feast_%d" % v
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w := 24
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pal: Dictionary = {
		"K": Color("#1A120E"),
		"B": Color("#9A6C38"),
		"G": Color("#E4B65E"),
		"D": Color("#5C3D1E"),
		"W": Color("#F5ECD8"),
		"R": Color("#D84A28"),
		"O": Color("#FF9436"),
		"Y": Color("#FFE066"),
		"H": Color("#52B848"),
		"S": Color("#7A381E"),
		"T": Color("#C87A34"),
		"P": Color("#C83862"),
	}
	var rows: Array[String] = []
	if v == 0:
		# Obsidian Pepper Stew bowl with rising steam curls & herbs
		rows = [
			".......W....W...........",
			"........W....W..........",
			".......W....W...........",
			"........................",
			"....KKKKKKKKKKKKKKKK....",
			"...KGGSSSSSSSSSSSSGGK...",
			"..KGSSRROOSSHHRROOSSGK..",
			"..KGGSSROYYSSHHROOSSGK..",
			"..KBBGGGGGGGGGGGGGGBBK..",
			"...KBBBBDDDDDDDDDBBBK...",
			"...KDBBBBBDDDDDBBBBDDK..",
			"....KDDDDDBBBBBDDDDDK...",
			".....KKKKKKKKKKKKKKK....",
			"......KBBBBBBBBBBBK.....",
			".......KKKKKKKKKKK......",
			"........................",
		]
	elif v == 1:
		# Caldera Flame Skewers on carved bronze platter
		rows = [
			"........................",
			"........W......W........",
			".........W......W.......",
			".....KKKKK..KKKKK.......",
			"....KRRROOKKTTYYTK......",
			"...KRRROOOHKTTYYTHK.....",
			"..KBBBBKKKKKKKKKKBBK....",
			".KGGGGSSRRROOOTTYGGGK...",
			".KGBBGGSSROOOTTYGGBGK...",
			"..KBBBBBBBBBBBBBBBBK....",
			"...KDDDDDDDDDDDDDDK.....",
			"....KKKKKKKKKKKKKK......",
			"........................",
			"........................",
			"........................",
			"........................",
		]
	else:
		# Ancient Amber Berry Tart with golden lattice crust
		rows = [
			"........................",
			"........................",
			"........................",
			"......KKKKKKKKKKKK......",
			"....KKGYYYYYYYYYYGKK....",
			"...KGYPYYGPYPYYGYPYGK...",
			"..KGYPPYYGPPPYYGYPPYGK..",
			"..KGGYYYYGGGGGGYYYYGGK..",
			".KBBGGGGGGGGGGGGGGGGBBK.",
			".KBBTTTTTTTTTTTTTTTTBBK.",
			"..KDDTTTTTTTTTTTTTTDDK..",
			"...KDDDDDDDDDDDDDDDDK...",
			"....KKKKKKKKKKKKKKKK....",
			"........................",
			"........................",
			"........................",
		]
	for y in range(mini(h, rows.size())):
		var r := rows[y]
		for x in range(mini(w, r.length())):
			var ch := r[x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_wooden_mug_tex() -> ImageTexture:
	var key := "prop_wooden_mug"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w := 12
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pal: Dictionary = {
		"K": Color("#1A120C"),
		"F": Color("#FFF8E6"),
		"C": Color("#E4D2AE"),
		"W": Color("#8C5932"),
		"D": Color("#5C371C"),
		"B": Color("#C49448"),
		"G": Color("#FFE082"),
	}
	var rows: Array[String] = [
		"....KKKK....",
		"...KFFFFK...",
		"..KFFCCFFK..",
		"..KGBBBBGGK.",
		"..KWWWDWWKK.",
		"..KWWWDWWKDK",
		"..KGBBBBGKDK",
		"..KWWWDWWKDK",
		"..KWWWDWWKK.",
		"..KWWWDWWK..",
		"..KGBBBBGGK.",
		"..KDDDDDDK..",
		"...KKKKKK...",
		"............",
	]
	for y in range(mini(h, rows.size())):
		var r := rows[y]
		for x in range(mini(w, r.length())):
			var ch := r[x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_pine_canopy_tex(variant: int = 0) -> ImageTexture:
	var v := posmod(variant, 2)
	var key := "prop_pine_canopy_%d" % v
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w := 36
	var h := 30
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#162414")
	var shade := Color("#254A24") if v == 0 else Color("#2B5028")
	var mid := Color("#3E7634") if v == 0 else Color("#48823A")
	var hi := Color("#6CA844") if v == 0 else Color("#7BB44C")
	var sun := Color("#A8CC5A")

	# 4 lush prehistoric conifer / araucaria stepped foliage tiers with crisp pixel clusters!
	var tiers: Array[Dictionary] = [
		{ "cy": 5,  "rx": 6.5,  "ry": 4.5 },
		{ "cy": 11, "rx": 11.0, "ry": 5.2 },
		{ "cy": 18, "rx": 14.5, "ry": 5.8 },
		{ "cy": 24, "rx": 16.2, "ry": 5.0 },
	]
	# Pass 1: Silhouette mask
	var mask := PackedByteArray()
	mask.resize(w * h)
	mask.fill(0)
	for y in range(h):
		for x in range(w):
			var inside := false
			for t in tiers:
				var dx := (float(x) - 17.5) / float(t["rx"])
				var dy := (float(y) - float(t["cy"])) / float(t["ry"])
				var j := sin(float(x) * 1.15 + float(v) * 1.7) * 0.14
				if dx * dx + dy * dy <= 1.0 + j:
					inside = true
					break
			if inside:
				mask[y * w + x] = 1

	# Pass 2: 1px crisp dark outline + stepped cel foliage bands + needle dither!
	for y in range(h):
		for x in range(w):
			if mask[y * w + x] == 0:
				continue
			var edge := false
			for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if nx < 0 or nx >= w or ny < 0 or ny >= h or mask[ny * w + nx] == 0:
					edge = true
					break
			if edge:
				img.set_pixel(x, y, outline)
				continue
			# Local tier shading (top-left sunlit, bottom-right deep shade, crisp needle clusters)
			var tier_mod := posmod(y, 7)
			var sun_bias := (17.5 - float(x)) * 0.035 + (20.0 - float(y)) * 0.025
			var cluster := ((x + y * 2 + v) % 4 == 0)
			if tier_mod <= 1 and sun_bias > 0.15:
				img.set_pixel(x, y, sun if cluster else hi)
			elif tier_mod <= 3 and sun_bias > -0.10:
				img.set_pixel(x, y, hi if cluster else mid)
			elif tier_mod <= 5:
				img.set_pixel(x, y, mid if cluster else shade)
			else:
				img.set_pixel(x, y, shade)

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


# ==============================================================================
# PROCEDURAL 32x32 PIXEL-ART SURFACE TEXTURE BUILDERS
# ==============================================================================

static func _hash2(x: int, y: int, seed_v: int = 0) -> int:
	var n := (x * 374761393 + y * 668265263 + seed_v * 1442695041) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return (n ^ (n >> 16)) & 0xFF


static func _build_slate_cracked_tiles() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var mortar := Color("#121826")
	var dark := Color("#253047")
	var mid := Color("#33425E")
	var lit := Color("#46597C")
	var bevel := Color("#61779E")
	var glint := Color("#3E8AA6")

	for y in range(32):
		var row_idx := y / 16
		var ly := y % 16
		var x_off := 8 if row_idx == 1 else 0
		for x in range(32):
			var tx := (x + x_off) % 16
			var h := _hash2(x, y, 11)
			var col := mid
			if ly == 0 or tx == 0:
				col = mortar
			elif ly == 1 or tx == 1:
				col = bevel if (h % 5 != 0) else lit
			elif ly == 15 or tx == 15:
				col = dark
			else:
				if h < 48:
					col = dark
				elif h > 206:
					col = lit
				else:
					col = mid
			img.set_pixel(x, y, col)

	# Crisp 1px diagonal fracture cracks & tiny storm-glass mineral flecks
	var cracks: Array[Vector2i] = [
		Vector2i(4, 3), Vector2i(5, 4), Vector2i(6, 5), Vector2i(6, 6), Vector2i(7, 7), Vector2i(8, 8),
		Vector2i(22, 4), Vector2i(23, 5), Vector2i(24, 5), Vector2i(25, 6), Vector2i(26, 7),
		Vector2i(12, 20), Vector2i(13, 21), Vector2i(14, 22), Vector2i(15, 22), Vector2i(16, 23),
		Vector2i(26, 22), Vector2i(27, 23), Vector2i(28, 24), Vector2i(28, 25),
	]
	for p in cracks:
		img.set_pixel(p.x, p.y, mortar)
		if p.x + 1 < 32:
			img.set_pixel(p.x + 1, p.y, glint if ((p.x + p.y) % 3 == 0) else lit)
	return ImageTexture.create_from_image(img)


static func _build_obsidian_chasm_tiles() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var deep := Color("#0A162C")
	var mid := Color("#112546")
	var vein := Color("#1D76B8")
	var bright := Color("#54E4FF")
	for y in range(32):
		for x in range(32):
			var h := _hash2(x, y, 19)
			var col := deep if h < 140 else mid
			if (x == 0 or y == 0 or x == 16 or y == 16) and ((x + y) % 3 != 0):
				col = vein
			elif (x + y) % 16 == 0:
				col = bright if (h > 165) else vein
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _build_crystal_faceted(dark_c: Color, mid_c: Color, lit_c: Color, spec_c: Color) -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			# 4 crisp angular crystal prism facets with razor-sharp ridge highlights!
			var diag1 := (x + y) % 16
			var diag2 := posmod(x - y, 16)
			var col := mid_c
			if diag1 == 0 or diag2 == 0:
				col = dark_c
			elif diag1 == 1 or diag2 == 1:
				col = spec_c if ((x + y) % 4 != 0) else lit_c
			elif diag1 < 6 and diag2 < 8:
				col = lit_c
			elif diag1 > 10:
				col = dark_c
			else:
				col = mid_c
			# Internal crystal sparkle pixel nodes
			if (x == 6 and y == 9) or (x == 22 and y == 25) or (x == 19 and y == 7):
				col = spec_c
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _build_bronze_riveted_band() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var groove := Color("#35200D")
	var dark := Color("#6E4822")
	var mid := Color("#966836")
	var lit := Color("#B88448")
	var bevel := Color("#DFB36B")
	var hi := Color("#FFF0B0")

	for y in range(32):
		for x in range(32):
			var h := _hash2(x, y, 27)
			var col := mid
			# Horizontal riveted banding
			if y == 0 or y == 7 or y == 24 or y == 31:
				col = groove
			elif y == 1 or y == 8 or y == 25:
				col = bevel
			elif y == 6 or y == 23 or y == 30:
				col = dark
			elif y < 7 or y > 24:
				col = lit if (x % 2 == 0) else mid
			else:
				# Brushed horizontal metal grain in center plate
				if y == 15 or y == 16:
					col = lit if (h > 90) else mid
				elif h < 50:
					col = dark
				elif h > 195:
					col = lit
				else:
					col = mid
			img.set_pixel(x, y, col)

	# Crisp 2x2 pixel rivets along top and bottom bronze straps
	for ry: int in [3, 27]:
		for rx: int in [3, 11, 19, 27]:
			img.set_pixel(rx, ry, hi)
			img.set_pixel(rx + 1, ry, bevel)
			img.set_pixel(rx, ry + 1, dark)
			img.set_pixel(rx + 1, ry + 1, groove)
	return ImageTexture.create_from_image(img)


static func _build_iron_riveted_plate() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var seam := Color("#14171F")
	var dark := Color("#262B38")
	var mid := Color("#363D4E")
	var lit := Color("#4D566C")
	var hi := Color("#78849E")

	for y in range(32):
		var ly := y % 16
		for x in range(32):
			var lx := x % 16
			var h := _hash2(x, y, 33)
			var col := mid
			if lx == 0 or ly == 0:
				col = seam
			elif lx == 1 or ly == 1:
				col = lit
			elif lx == 15 or ly == 15:
				col = dark
			elif h < 55:
				col = dark
			elif h > 210:
				col = lit
			img.set_pixel(x, y, col)

	for by: int in [0, 16]:
		for bx: int in [0, 16]:
			for off: Vector2i in [Vector2i(3, 3), Vector2i(12, 3), Vector2i(3, 12), Vector2i(12, 12)]:
				img.set_pixel(bx + off.x, by + off.y, hi)
				img.set_pixel(bx + off.x + 1, by + off.y + 1, seam)
	return ImageTexture.create_from_image(img)


static func _build_boulder_magnetic_basalt() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var crack := Color("#161A26")
	var dark := Color("#2B3144")
	var mid := Color("#3E465E")
	var lit := Color("#58627E")
	var amber := Color("#D88E30")

	for y in range(32):
		for x in range(32):
			var h := _hash2(x, y, 41)
			var cell := ((x / 8) + (y / 8)) % 2
			var col := mid if cell == 0 else dark
			if h > 195:
				col = lit
			elif h < 35:
				col = dark
			img.set_pixel(x, y, col)

	# Sharp angular rock cleavage lines + subtle embedded amber ore flecks
	for i in range(32):
		var cy1 := posmod(6 + (i / 3) * 2 + (i % 2), 32)
		var cy2 := posmod(22 - (i / 4) * 2, 32)
		img.set_pixel(i, cy1, crack)
		img.set_pixel(i, posmod(cy1 - 1, 32), lit)
		img.set_pixel(i, cy2, crack)
		if i % 7 == 0:
			img.set_pixel(i, posmod(cy2 + 1, 32), amber)
	return ImageTexture.create_from_image(img)


static func _build_limestone_mossy_pillar() -> ImageTexture:
	## Weathered mossy limestone column with vertical flutes, overhanging pixel moss,
	## and a carved central First Accord glowing emerald-gold rune band!
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var flute_dark := Color("#4B4F49")
	var stone_dark := Color("#747870")
	var stone_mid := Color("#96988E")
	var stone_lit := Color("#B8B9AC")
	var moss_dark := Color("#1E3822")
	var moss_mid := Color("#355E36")
	var moss_lit := Color("#548548")
	var band_trim := Color("#3A3224")
	var band_bg := Color("#524838")
	var rune_emerald := Color("#54F2A2")
	var rune_gold := Color("#FFE074")

	for y in range(32):
		for x in range(32):
			var h := _hash2(x, y, 53)
			# Vertical Greek/Paleo column flutes every 8px
			var fx := x % 8
			var col := stone_mid
			if fx == 0:
				col = flute_dark
			elif fx == 1 or fx == 2:
				col = stone_lit if (h > 60) else stone_mid
			elif fx == 6 or fx == 7:
				col = stone_dark
			else:
				col = stone_mid if (h > 80) else stone_dark

			# Horizontal carved First Accord rune band (y = 12..19)
			if y == 11 or y == 20:
				col = band_trim
			elif y == 12 or y == 19:
				col = stone_lit if (x % 2 == 0) else band_bg
			elif y >= 13 and y <= 18:
				col = band_bg
				var rx := x % 8
				var ry := y - 13
				# Crisp repeating carved diamond/chevron Accord glyph!
				var is_glyph := (
					(ry == 0 and rx == 4)
					or (ry == 1 and (rx == 3 or rx == 5))
					or (ry == 2 and (rx == 2 or rx == 4 or rx == 6))
					or (ry == 3 and (rx == 2 or rx == 4 or rx == 6))
					or (ry == 4 and (rx == 3 or rx == 5))
					or (ry == 5 and rx == 4)
				)
				if is_glyph:
					col = rune_gold if (rx == 4 and (ry == 2 or ry == 3)) else rune_emerald
				elif rx == 0:
					col = band_trim

			# Weathered limestone top cornice (y = 0..1 keeps cylinder caps pale stone!) + overhanging moss vines (y = 2..8)
			var moss_drop := 5 + ((x * 5 + 3) % 4)
			if x % 8 == 0 or x % 8 == 7:
				moss_drop += 2
			if y <= 1:
				col = stone_lit if ((x + y) % 3 != 0) else stone_mid
			elif y >= 2 and y < moss_drop:
				if y == moss_drop - 1:
					col = moss_dark
				elif y <= 3 or h > 175:
					col = moss_lit
				else:
					col = moss_mid
			elif y > 26 and (x % 8 <= 2) and h > 110:
				col = moss_mid if (h > 175) else moss_dark

			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _build_limestone_floor_tiles() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var seam := Color("#464D54")
	var dark := Color("#788088")
	var mid := Color("#9AA2A8")
	var lit := Color("#B8C0C4")
	var gold_inlay := Color("#C99E4C")
	var moss := Color("#4B7F44")

	for y in range(32):
		var ly := y % 16
		for x in range(32):
			var lx := x % 16
			var h := _hash2(x, y, 59)
			var col := mid
			if lx == 0 or ly == 0:
				col = moss if (h > 195) else seam
			elif lx == 1 or ly == 1:
				col = lit
			elif lx == 15 or ly == 15:
				col = dark
			elif (lx == 3 or lx == 12) and (ly == 3 or ly == 12):
				col = gold_inlay
			elif h < 45:
				col = dark
			elif h > 210:
				col = lit
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _build_astrolabe_bronze_engraved() -> ImageTexture:
	## Engraved ancient bronze for Observatory astrolabe rings, telescope & zodiac arcs.
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var etch := Color("#3A230D")
	var dark := Color("#734D22")
	var mid := Color("#9E7036")
	var lit := Color("#C28F4A")
	var gilt := Color("#EDD07E")
	var star := Color("#FFF6C4")

	for y in range(32):
		for x in range(32):
			var h := _hash2(x, y, 67)
			var col := mid
			# Engraved outer border & degree measurement ticks!
			if y == 0 or y == 31:
				col = etch
			elif y == 1 or y == 30:
				col = gilt
			elif (y >= 2 and y <= 5) or (y >= 26 and y <= 29):
				if x % 4 == 0:
					col = etch
				elif x % 4 == 1:
					col = gilt
				else:
					col = dark
			elif y == 6 or y == 25:
				col = etch
			else:
				# Center geometric zodiac band with repeating etched compass stars
				var gx := x % 16
				var gy := y - 16
				var dist := absi(gx - 8) + absi(gy)
				if dist == 6:
					col = etch
				elif dist == 5:
					col = gilt
				elif dist <= 1:
					col = star
				elif dist == 2:
					col = lit
				elif gy == 0 and (gx < 3 or gx > 13):
					col = etch
				else:
					col = lit if (h > 180) else (dark if h < 60 else mid)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _build_star_chart_floor() -> ImageTexture:
	## Deep slate observatory stone tiles inlaid with golden brass star-chart circles & constellations!
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var seam := Color("#0D1224")
	var dark := Color("#19223B")
	var mid := Color("#233052")
	var lit := Color("#31426E")
	var brass := Color("#A8823A")
	var brass_hi := Color("#E2BC64")
	var star_cyan := Color("#78F4FF")
	var star_gold := Color("#FFF094")

	for y in range(32):
		for x in range(32):
			var h := _hash2(x, y, 73)
			var col := mid
			if x == 0 or y == 0:
				col = seam
			elif x == 1 or y == 1:
				col = lit
			elif x == 31 or y == 31:
				col = dark
			else:
				col = dark if (h < 70) else (lit if h > 218 else mid)

			# Inlaid circular brass astrolabe arc centered at (16, 16)
			var dx := float(x) - 15.5
			var dy := float(y) - 15.5
			var r := sqrt(dx * dx + dy * dy)
			if absf(r - 11.0) < 0.72 or absf(r - 5.5) < 0.65:
				col = brass_hi if ((x + y) % 3 == 0) else brass
			elif (x == 16 or y == 16) and (x > 2 and x < 30 and y > 2 and y < 30):
				if (x + y) % 2 == 0:
					col = brass
			img.set_pixel(x, y, col)

	# 3 crisp twinkling pixel stars inlaid on the star chart!
	var stars: Array[Dictionary] = [
		{ "p": Vector2i(16, 16), "c": star_gold },
		{ "p": Vector2i(8, 9),   "c": star_cyan },
		{ "p": Vector2i(24, 22), "c": star_cyan },
		{ "p": Vector2i(23, 8),  "c": star_gold },
	]
	for st in stars:
		var p: Vector2i = st["p"] as Vector2i
		var c: Color = st["c"] as Color
		img.set_pixel(p.x, p.y, c)
		for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: int = p.x + off.x
			var ny: int = p.y + off.y
			if nx >= 1 and nx < 31 and ny >= 1 and ny < 31:
				img.set_pixel(nx, ny, c.darkened(0.45))
	return ImageTexture.create_from_image(img)


static func _build_wood_plank_grain() -> ImageTexture:
	## Warm oak planked wood-grain (4 planks per 32px with staggered butt joints & iron nail heads).
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var groove := Color("#361E10")
	var dark := Color("#6E4222")
	var mid := Color("#8B5730")
	var lit := Color("#A86E40")
	var hi := Color("#C28752")
	var nail := Color("#2B2624")

	var plank_joints: Array[int] = [14, 26, 8, 21]
	for y in range(32):
		var p_idx := y / 8
		var ly := y % 8
		var joint_x := plank_joints[p_idx]
		for x in range(32):
			var h := _hash2(x / 3, y, 81 + p_idx)
			var col := mid
			if ly == 0 or x == joint_x:
				col = groove
			elif ly == 1:
				col = hi if (h > 130) else lit
			elif ly == 7:
				col = dark
			else:
				# Horizontal flowing pixel wood-grain streaks
				var grain := (x + (p_idx * 7) + (ly * 2)) % 11
				if grain == 0 or h < 52:
					col = dark
				elif grain == 5 or h > 200:
					col = lit
				else:
					col = mid
			img.set_pixel(x, y, col)
		# Plank nail heads flanking each butt joint
		if ly == 2 or ly == 5:
			img.set_pixel(posmod(joint_x - 2, 32), y, nail)
			img.set_pixel(posmod(joint_x + 2, 32), y, nail)
	return ImageTexture.create_from_image(img)


static func _build_hearth_stone_masonry() -> ImageTexture:
	## Running-bond warm stone hearth masonry with crisp mortar seams & beveled stone tops.
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var mortar := Color("#221A16")
	var dark := Color("#4B3F37")
	var mid := Color("#635348")
	var lit := Color("#7C6859")
	var hi := Color("#96806E")

	var row_offsets: Array[int] = [0, 7, 3, 11]
	for y in range(32):
		var r := y / 8
		var ly := y % 8
		var off := row_offsets[r]
		for x in range(32):
			var bx := (x + off) % 16
			var stone_id := ((x + off) / 16) + r * 3
			var h := _hash2(x, y, 91)
			var base := mid
			if stone_id % 3 == 0:
				base = lit
			elif stone_id % 3 == 1:
				base = dark
			var col := base
			if ly == 0 or bx == 0:
				col = mortar
			elif ly == 1 or bx == 1:
				col = hi if (base != dark) else lit
			elif ly == 7 or bx == 15:
				col = dark.darkened(0.18)
			elif h < 45:
				col = base.darkened(0.14)
			elif h > 215:
				col = base.lightened(0.12)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _build_hearth_dark_soot() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var soot := Color("#130E0F")
	var brick := Color("#23191A")
	var ember := Color("#B84414")
	var glow := Color("#FF9436")
	for y in range(32):
		for x in range(32):
			var h := _hash2(x, y, 97)
			var col := soot if (y % 8 == 0 or ((x + (y / 8) * 6) % 12 == 0)) else brick
			if y >= 24 and h > 165:
				col = glow if h > 220 else ember
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _build_woven_runner_rug() -> ImageTexture:
	## Crimson-and-gold woven tapestry runner with stepped herringbone wool & geometric trim!
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var border_dark := Color("#3B1410")
	var gold := Color("#E2AE42")
	var gold_hi := Color("#FFE68A")
	var crim_dark := Color("#641A20")
	var crim_mid := Color("#88262E")
	var crim_lit := Color("#A8343C")

	for y in range(32):
		for x in range(32):
			var col := crim_mid
			# Left & right woven golden tapestry borders
			if x == 0 or x == 31 or x == 4 or x == 27:
				col = border_dark
			elif x == 1 or x == 30:
				col = gold_hi if (y % 2 == 0) else gold
			elif x == 2 or x == 29:
				col = gold if ((x + y) % 2 == 0) else border_dark
			elif x == 3 or x == 28:
				col = gold
			else:
				# Herringbone weave + central woven gold diamonds!
				var dy := posmod(y, 16) - 8
				var dx := x - 16
				var manh := absi(dx) + absi(dy)
				if manh == 5:
					col = gold
				elif manh == 4:
					col = gold_hi if (y % 2 == 0) else crim_dark
				elif manh <= 1:
					col = gold_hi
				else:
					var zig := ((x + (y if (x % 4 < 2) else -y)) & 3)
					col = crim_lit if zig == 0 else (crim_dark if zig == 2 else crim_mid)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _build_bark_pixel_trunk() -> ImageTexture:
	## Rough prehistoric redwood/conifer pixel bark with vertical ridges & mossy crevices!
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var fissure := Color("#23150E")
	var dark := Color("#462B1C")
	var mid := Color("#613E29")
	var lit := Color("#7E5338")
	var moss_dark := Color("#325D2A")
	var moss_lit := Color("#5A923E")

	for y in range(32):
		for x in range(32):
			var wobble := int(round(sin(float(y) * 0.45 + float(x / 6)) * 1.0))
			var rx := posmod(x + wobble, 6)
			var h := _hash2(x, y / 2, 107)
			var col := mid
			if rx == 0:
				col = fissure
			elif rx == 1:
				col = lit if (h > 85) else mid
			elif rx == 5:
				col = dark
			else:
				col = mid if (h > 90) else dark

			# Occasional horizontal bark knots & mossy patches on the left/base side
			if (y == 10 or y == 23) and (rx >= 2 and rx <= 4):
				col = fissure
			elif x < 10 and (rx == 0 or rx == 5) and h > 125:
				col = moss_lit if (h > 185) else moss_dark
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _build_basalt_mossy_cliff() -> ImageTexture:
	## Columnar dark basalt cliff face capped with lush overhanging pixel moss matching 2D ferns!
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var crack := Color("#191820")
	var dark := Color("#2F2D38")
	var mid := Color("#42404E")
	var lit := Color("#5A5769")
	var moss_outline := Color("#1E3B1C")
	var moss_dark := Color("#34642C")
	var moss_mid := Color("#4E8A3A")
	var moss_hi := Color("#7BB44C")

	for y in range(32):
		for x in range(32):
			var h := _hash2(x, y, 113)
			# Vertical columnar basalt fracture seams every 8px + stepped horizontal ledges
			var cx := x % 8
			var col := mid
			if cx == 0 or (y == 18 and cx > 2) or (y == 26 and cx < 6):
				col = crack
			elif cx == 1 or (y == 19 and cx > 2) or (y == 27 and cx < 6):
				col = lit
			elif cx == 7:
				col = dark
			elif h < 55:
				col = dark
			elif h > 210:
				col = lit

			# Overhanging jagged pixel moss cap across top 7..11 rows!
			var moss_h := 6 + ((x * 3 + (x / 4) * 2) % 5)
			if y < moss_h:
				if y == moss_h - 1:
					col = moss_outline
				elif y == 0 or y == 1:
					col = moss_hi if ((x + y) % 2 == 0) else moss_mid
				elif y < moss_h - 3:
					col = moss_hi if (h > 185) else moss_mid
				else:
					col = moss_dark
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _build_pixel_clouds_band() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var hi := Color("#EEF4FF")
	var mid := Color("#C2D0E6")
	var shade := Color("#889BB8")
	for y in range(32):
		for x in range(32):
			var wave := int(round(sin(float(x) * 0.4) * 2.5))
			var yy := y + wave
			if yy < 11:
				img.set_pixel(x, y, hi)
			elif yy < 22:
				img.set_pixel(x, y, mid)
			else:
				img.set_pixel(x, y, shade)
	return ImageTexture.create_from_image(img)


static func _build_meteorite_cosmic_rock() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var deep := Color("#1B1626")
	var dark := Color("#2E2640")
	var mid := Color("#42385A")
	var lit := Color("#625482")
	var vein_m := Color("#E254E8")
	var vein_c := Color("#5AE8FF")
	for y in range(32):
		for x in range(32):
			var h := _hash2(x, y, 131)
			var col := mid if (h > 90) else dark
			if h > 210:
				col = lit
			elif h < 35:
				col = deep
			if (x + y) % 14 == 0:
				col = vein_m if (x % 2 == 0) else deep
			elif posmod(x - y, 16) == 0:
				col = vein_c if (y % 2 == 0) else deep
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
