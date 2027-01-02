extends RefCounted

# Patterns grow out from the body, bottom to top. 1 is the deep shadow
# and 4 the lit rim. The opaque donor is always drawn in front of the roots.
const Crests := preload("res://systems/jurassic_fusion_art.gd")
const FEATHER := [
	"                      44", "                   44431", "                4443331",
	"             4443333221", "           44333332211", "         44333322111 44",
	"       4433343221344431", "     44333432243333321", "    43334432433332211",
	"   433443243332211", "  4334324333222444444", " 4334324332243333331",
	"4334324322433333211", "43232432433222111", "432243243222344444",
	"43243243224333321", "4323243243322211", "4324324322111",
	"43232432233444", "4322432233321", "432322221111", "43222111", "32211", "11"
]
const LOTUS := [
	"       4", "      434", "     43334", " 4   43234   4", " 34 4322234 43",
	" 4344321234434", " 4334321234334", " 433342123334", "  4333424334",
	"443433343334344", " 4334423244334", "  43324442334", "   122343221",
	"    1123211", "      121"
]
const FOX_FIRE := [
	"         4", "        43", "       432", "       432", "      4332",
	"  4   43332", " 43  433432", " 43 4334432   4", " 43433444332 43",
	"433334444332432", "433344434433332", "433443333443332", "43443322334332",
	"43433211233332"," 43321  12332","  321   1232","  21     21"
]
const LIGHTNING := [
	"                 44", "               4431", "             44331",
	"           443331", "         4433321", "       44333321", "     443333321",
	"   4433333221", " 443333332211111", "4333333333333344", "1222222223334431",
	" 1111122334431", "    12234431","   1234431", "  123431", " 12341", "1231", "11"
]
const MOON := [
	"      4444", "    443321", "   43321", "  43321", " 43321", " 43321",
	"433321", "433321", "433321", "4333321", "43333321     4", " 4333332111443",
	"  43333333332", "   123333322", "     122221", "       11"
]
const SPIRE := [
	"        4", "       434", "      4334", "      4334", "     43334",
	"    434334", "    434332", "   4344332", "  43434332", "  43434332",
	" 434334332", " 434332432", "4343332432", "4433322432", "4322222321", "322111121",
	"21444441", "1433332", "322221", "11111"
]
const LAUREL := [
	"       44", "      431", "      431", "   4 431", "  43431  44",
	"  434314431", "  43244321", "   32411", " 4  43  44", "431 434431",
	"432432321", " 4324311", "  143 444", "   434321", "  433211", " 431", "431"
]
const CROWN := [
	"        4", "       434", "  4   43234   4", " 434   434   434",
	" 232   434   232", "  434  434  434", "  4344434344434", "  4323344433234",
	"   43342124334", "   43243434234", "   43324442334", "   42222222224",
	"   14444444441", "    111111111"
]
const THEMES := {
	"Phoenix": ["321735", "ab303b", "ff8231", "fff2a6", "fa4237"],
	"Kirin": ["122040", "116160", "67d899", "fcffe1", "f2af48"],
	"Leviathan": ["181938", "2e4887", "27b6bf", "dafffc", "38effc"],
	"Ammon": ["231633", "573b6e", "bf79aa", "fff1bc", "f49c4b"],
	"Pegasus": ["1b203b", "40578b", "a29ae2", "fffbea", "93d5fd"],
	"Lotus": ["221333", "8a2955", "fb7794", "fff2c6", "facc45"],
	"Kitsune": ["230f33", "612366", "d65458", "fff3e0", "39edcd"],
	"Raijin": ["1c1843", "463594", "9871cb", "ffffc7", "ffb130"],
	"Moon hare": ["1a1433", "4a3787", "9999f9", "fffad9", "ffd778"],
	"Griffin": ["2c1830", "944033", "d89041", "ffffcf", "ffdc89"],
	"Yggdrasil": ["162337", "185548", "80bc64", "fffaca", "cfe947"],
	"Excalibur": ["161632", "25466a", "74aabc", "fffaee", "edb040"]
}
const BY_TYPE := {
	"fire": ["Phoenix", "Kitsune"], "water": ["Leviathan", "Lotus"],
	"grass": ["Yggdrasil", "Lotus"], "electric": ["Raijin", "Kirin"],
	"ice": ["Pegasus", "Excalibur"], "bug": ["Lotus", "Yggdrasil"],
	"fighting": ["Griffin", "Raijin"], "rock": ["Ammon", "Griffin"],
	"ground": ["Kirin", "Ammon"], "normal": ["Moon hare", "Griffin"],
	"ghost": ["Kitsune", "Moon hare"], "dark": ["Kitsune", "Ammon"],
	"dragon": ["Kirin", "Leviathan"], "steel": ["Excalibur", "Raijin"],
	"psychic": ["Moon hare", "Pegasus"], "flying": ["Phoenix", "Pegasus"],
	"poison": ["Leviathan", "Kitsune"], "fairy": ["Lotus", "Moon hare"]
}
const SPECIFIC := {
	"kindlony":"Phoenix", "finnyx":"Leviathan", "cycylo":"Lotus", "pyrodon":"Griffin",
	"tidalyx":"Excalibur", "verdalo":"Yggdrasil", "ambree":"Kitsune", "pteravolt":"Raijin",
	"ambershell":"Ammon", "nautilore":"Ammon", "solatitan":"Phoenix", "chonk_2_0":"Moon hare",
}
static var _cache := {}

static func theme(species: String, identity: String) -> String:
	# Choose a legend for the whole lineage. In particular, starter trios
	# should not all inherit the third parent's Water motif.
	if identity.count(".") == 2:
		var first := identity.get_slice(".", 0)
		var trios := {"kindlony":"Phoenix", "pyrodon":"Kirin", "ignition_fossil":"Excalibur", "dragonite":"Griffin", "lugia":"Pegasus"}
		return str(trios.get(first, THEMES.keys()[identity.hash() % THEMES.size()]))
	if species == identity and SPECIFIC.has(species):
		return SPECIFIC[species]
	var types: Array = GameState.get_species_data(species).get("types", [])
	var slot := (identity.hash() >> 4) % maxi(1, types.size())
	var family := str(types[slot]).to_lower() if not types.is_empty() else ""
	if family == "bug":
		return ["Lotus", "Yggdrasil", "Kitsune", "Leviathan", "Ammon", "Raijin", "Excalibur", "Griffin"][(identity.hash() >> 8) % 8]
	var pool: Array = BY_TYPE.get(family, THEMES.keys())
	return pool[identity.hash() % pool.size()]

static func _stamp(dst: Image, donor: Image, offset: Vector2i, along: float, motif: Array, inks: Array, side: int, scale: float, pivot: int = 2) -> void:
	var root := offset + Crests._socket(donor, roundi(donor.get_width() * along))
	root.x -= roundi((pivot - 2) * scale) * side
	Crests._paint(dst, root, motif, inks, side, scale)

static func offset_shoulder(donor: Image, origin: Vector2i, pos: float) -> Vector2i:
	var anchor := Crests._socket(donor, roundi(donor.get_width() * pos))
	return origin + anchor + Vector2i(0, mini(8, donor.get_height() / 5))

# Render once per visual identity, never per animation frame. No disk writes.
static func draw(texture: Texture2D, identity: String, myth: String, core_colors: Array = []) -> Texture2D:
	if texture == null:
		return null
	var cache_key := identity + "/" + myth
	if _cache.has(cache_key):
		return _cache[cache_key]
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var bounds := image.get_used_rect()
	if not bounds.has_area():
		return texture
	var donor := image.get_region(bounds)
	var ratio := 68.0 / maxi(bounds.size.x, bounds.size.y)
	donor.resize(maxi(1, roundi(bounds.size.x * ratio)), maxi(1, roundi(bounds.size.y * ratio)), Image.INTERPOLATE_NEAREST)
	var paint: Array = THEMES[myth]
	var dark := Color(paint[0])
	var shade := Color(paint[1])
	var mid := Color(paint[2])
	var light := Color(paint[3])
	var accent := Color(paint[4])
	if core_colors.size() == 3:
		shade = shade.lerp(core_colors[0], 0.44)
		mid = mid.lerp(core_colors[1], 0.56)
		accent = core_colors[2]
	var ink := [dark, shade, mid, light]
	var trim := [dark, accent.darkened(0.45), accent, light]
	var ramp := [dark, dark.lerp(shade, 0.52), shade, shade.lerp(mid, 0.5), mid, mid.lerp(light, 0.46), light]
	var composite := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var origin := Vector2i((96 - donor.get_width()) / 2, 91 - donor.get_height())
	for y in donor.get_height():
		for x in donor.get_width():
			var px := donor.get_pixel(x, y)
			if px.a8 < 128:
				donor.set_pixel(x, y, Color.TRANSPARENT)
				continue
			var lum := px.r * 0.32 + px.g * 0.52 + px.b * 0.16
			# Keep painted eyes, teeth and deep ink. Lift shadowed scales so the
			# jaw, arms and chest of dark cave species remain legible at 1x.
			if lum < 0.085 or lum > 0.94:
				continue
			var tone: Color = ramp[clampi(roundi(pow(lum, 0.8) * 6.0), 0, 6)]
			if px.s > 0.55 and px.v > 0.78 and lum > 0.35:
				tone = tone.lerp(accent, 0.52)
			donor.set_pixel(x, y, tone.lerp(Color(px.r, px.g, px.b), 0.42 if px.s > 0.65 else 0.28))
	var spread := 0.16 + float(identity.hash() % 5) * 0.017
	for side: int in [-1, 1]:
		var pos := 0.5 + side * spread
		match myth:
			"Phoenix", "Pegasus", "Griffin":
				var shoulder := offset_shoulder(donor, origin, pos)
				Crests._paint(composite, shoulder, FEATHER, ink if myth != "Griffin" else trim, side, 1.15)
				if myth == "Phoenix":
					_stamp(composite, donor, origin, 0.5 + side * 0.08, Crests.PLUME, trim, side, 0.85)
			"Kirin":
				_stamp(composite, donor, origin, pos, Crests.HORN, trim, side, 1.12)
				_stamp(composite, donor, origin, 0.5 + side * 0.1, LAUREL, ink, side, 0.86)
			"Leviathan":
				_stamp(composite, donor, origin, pos, Crests.FIN, ink, side, 1.38)
			"Ammon":
				_stamp(composite, donor, origin, pos, Crests.CURL, trim, -side, 1.15)
			"Lotus", "Yggdrasil":
				_stamp(composite, donor, origin, pos, LAUREL, trim, side, 1.1)
				_stamp(composite, donor, origin, 0.5 + side * 0.11, LOTUS if myth == "Lotus" else Crests.HORN, ink, side, 0.92, 7 if myth == "Lotus" else 2)
			"Raijin":
				_stamp(composite, donor, origin, pos, LIGHTNING, trim, side, 1.12)
			"Moon hare":
				_stamp(composite, donor, origin, pos, Crests.PLUME, ink, side, 1.03)
			"Excalibur":
				_stamp(composite, donor, origin, pos, SPIRE, ink, side, 1.05)
			"Kitsune":
				_stamp(composite, donor, origin, pos, FOX_FIRE, trim, side, 1.0, 6)
	match myth:
		"Lotus": _stamp(composite, donor, origin, 0.5, LOTUS, ink, 1, 1.47, 7)
		"Moon hare", "Ammon": _stamp(composite, donor, origin, 0.5, MOON, trim, 1, 1.13, 6)
		"Griffin", "Excalibur": _stamp(composite, donor, origin, 0.5, CROWN, trim, 1, 1.15, 8)
		"Leviathan", "Kirin", "Pegasus", "Raijin": _stamp(composite, donor, origin, 0.5, SPIRE, trim, 1, 1.08)
		"Kitsune": _stamp(composite, donor, origin, 0.5, FOX_FIRE, ink, 1, 1.27, 6)
	composite.blend_rect(donor, Rect2i(Vector2i.ZERO, donor.get_size()), origin)
	var result := ImageTexture.create_from_image(outline(composite, dark.darkened(0.32)))
	if _cache.size() >= 192:
		_cache.erase(_cache.keys()[0])
	_cache[cache_key] = result
	return result

# A few locally generated cutouts lost their outside ink along pale edges.
# Limit the repair to the local plate evolutions, never similarly named imports.
static func finish_local(texture: Texture2D, species: String) -> Texture2D:
	if not species.ends_with("breon") or not GameState.SPECIES_BASE_DATA.has(species) or species == "umbreon":
		return texture
	var key := "ink/" + species
	if not _cache.has(key):
		var img := texture.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_cache[key] = ImageTexture.create_from_image(outline(img, Color("221b34")))
	return _cache[key]

static func outline(src: Image, ink: Color) -> Image:
	var out := src.duplicate() as Image
	var bounds := Rect2i(Vector2i.ZERO, src.get_size())
	for y in src.get_height():
		for x in src.get_width():
			if src.get_pixel(x, y).a8 < 128:
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var p := Vector2i(x, y) + step
				if bounds.has_point(p) and src.get_pixelv(p).a8 < 128:
					out.set_pixelv(p, ink)
	return out
