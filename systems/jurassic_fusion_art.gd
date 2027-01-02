extends RefCounted

# Fossil crests are drawn on the live donor silhouette. Each row is a
# pixel-art scanline, from the tip to the root. 1 is the ink shadow,
# 2–3 are the planes of the plate, 4 is its illuminated edge.
const SCUTE := [
	"          44", "        4431", "      443321", "     4333221",
	"    4333221", "   43332211", "  43332211", " 433322211",
	"433322211", "43322211", "3322211", "222211", "11111",
]
const FIN := [
	"  4", "  34    44", "  334  431", "  32344331   4",
	"  32243331443", "  32223214321", " 43221213221", " 4322123221",
	" 432123221", " 43213221", " 4323221", " 232221", "  2221", "  211",
]
const BLADE := [
	"            4", "          44", "        4431", "      44331",
	"    443331", "  44333211", " 43333221111", " 4333223334444",
	" 43233333221", " 433322211", " 4322211", " 32211", " 211",
]
const HORN := [
	"        4", "        34", "        34", "   4    234", "  34    234",
	"  34   234", "  234  234", "  23342334", "   233334", "    2334",
	"    234    44", "    234   43", "    234  431", "    2344431",
	"    233331", "   23311", "  4331", " 4321", " 4321", " 321",
]
const PLUME := [
	"           44", "          431", "          431", "         4331",
	"     4  4331", "     4343321", "     433321   44", "    4333221 4431",
	"    43332214331", "   43322333331", "  43322433321", " 43322443221",
	" 4322433221", " 432433221  44", "4324332214431", "432332233321",
	"4323222221", "322222111", "222211", "111",
]
const CURL := [
	"      444444", "    4433333344", "   433322223334", "  43322111122334",
	" 43321      1234", " 4321   44   1234", "43221  4334  1234", "4321   1234444234",
	"4321    12333334", "43221    112224", " 43221     111", " 433221",
	"  4333221111", "   44333333344", "    11444333334", "       112223334",
	"           12234", "            1223",
]

const MYTHS := {
	"phoenix": ["PHOENIX", "#321936", "#b13539", "#f07c35", "#ffe8a2"],
	"kirin": ["KIRIN", "#10233e", "#1b6866", "#69c7a1", "#ffdc83"],
	"ammon": ["AMMON", "#231839", "#504570", "#9878a9", "#ffe4a3"],
	"leviathan": ["LEVIATHAN", "#122240", "#1d538c", "#46bbcf", "#b7ffec"],
}

static func original(id: String) -> bool:
	if id in ["", "audino", "ignition_fossil", "conduit_fossil", "extinction_fossil"]:
		return false
	# Expansion species live outside the starter and fossil table.
	return (GameState.SPECIES_BASE_DATA.has(id) or OtterLineSpeciesDB.is_otter_line(id)
		or ChonkSpeciesDB.is_chonk(id) or AmbreeEvolutionDB.is_ambree_line(id)
		or OriginalLegendariesDB.is_original_legendary(id) or ElementalRegiDB.is_elemental_regi(id)
		or ExclusiveAnomaliesDB.is_exclusive_anomaly(id) or TyranidSpeciesDB.is_tyranid(id))

static func supports(head: String, body: String) -> bool:
	return not head.is_empty() and not body.is_empty() and (original(head) or original(body))

static func theme(head: String, _body: String) -> Dictionary:
	var types: Array = GameState.get_species_data(head).get("types", [])
	var kind := str(types[0]).to_lower() if not types.is_empty() else ""
	var key := "ammon"
	match kind:
		"fire", "flying", "fighting", "dragon": key = "phoenix"
		"grass", "fairy", "electric", "normal": key = "kirin"
		"water", "ice", "poison", "bug": key = "leviathan"
	var entry: Array = MYTHS[key]
	return {"theme_key": key, "label": entry[0], "tag": entry[0], "ramp": entry.slice(1), "glow": entry[4]}


static func _socket(sprite: Image, center: int) -> Vector2i:
	# Seat the root inside a continuous run of paint. Ignore stray whiskers,
	# wings and transparent gaps. Stay close to the intended attachment.
	var best := Vector2i(center, sprite.get_height() / 2)
	var cost := INF
	for x in range(sprite.get_width()):
		var run := 0
		for y in range(sprite.get_height()):
			run = run + 1 if sprite.get_pixel(x, y).a8 > 127 else 0
			if run < 4:
				continue
			var distance := absf(float(x - center)) * 3.5 + y
			if distance < cost:
				best = Vector2i(x, y)
				cost = distance
			break
	return best


static func _paint(dst: Image, root: Vector2i, pattern: Array, palette: Array, direction: int, scale: float) -> void:
	var height := roundi(pattern.size() * scale)
	var pivot := roundi((14 if pattern == CURL else 2) * scale)
	for y in range(height):
		var line: String = pattern[floori(y / scale)]
		for x in range(roundi(line.length() * scale)):
			var tone := int(line[floori(x / scale)])
			if tone == 0:
				continue
			var pos := root + Vector2i((x - pivot) * direction, y - height + 1)
			if Rect2i(Vector2i.ZERO, dst.get_size()).has_point(pos):
				dst.set_pixelv(pos, palette[tone - 1])

static func render(sprite: Image, bounds: Rect2i, head: String, body: String, tribute: bool, skin: Array, accent: Color) -> Image:
	if not bounds.has_area():
		return sprite
	var donor := sprite.get_region(bounds)
	var ratio := 68.0 / maxi(donor.get_width(), donor.get_height())
	donor.resize(maxi(1, roundi(bounds.size.x * ratio)), maxi(1, roundi(bounds.size.y * ratio)), Image.INTERPOLATE_NEAREST)
	var output := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var origin := Vector2i((96 - donor.get_width()) / 2, 90 - donor.get_height())
	var myth := str(theme(head, body)["theme_key"])
	var seed_value := (head + "." + body).hash()
	var edge := accent.lightened(0.38)
	var bone := Color("#fff0bf").lerp(edge, 0.3)
	var palette := [skin[0], skin[2], edge, bone]
	var width := donor.get_width()
	if tribute:
		var motif: Array = {"kirin": HORN, "phoenix": PLUME, "ammon": CURL, "leviathan": FIN}[myth]
		palette = [skin[0], skin[2], skin[4], accent.lightened(0.18)]
		for side in [-1, 1]:
			var anchor := _socket(donor, roundi(width * (0.50 + side * 0.19)))
			var direction: int = -side if myth == "ammon" else side
			var size := 1.25 if myth == "leviathan" else (0.9 + (seed_value % 4) * 0.07)
			_paint(output, origin + anchor, motif, palette, direction, size)
		if myth in ["phoenix", "leviathan"]:
			_paint(output, origin + _socket(donor, width / 2), motif, palette, 1, 0.82)
	else:
		var crest: Array = {"kirin": BLADE, "phoenix": SCUTE, "ammon": SCUTE, "leviathan": FIN}[myth]
		var count := 3 + seed_value % 3
		for i in range(count):
			var pct := float(i) / (count - 1)
			var root := _socket(donor, roundi(width * (0.25 + pct * 0.54)))
			var size := (1.74 - pct * 0.84) * (0.96 + (seed_value >> 1) % 6 * 0.025)
			_paint(output, origin + root, crest, palette, -1 if i == 0 and myth == "ammon" else 1, size)
	output.blend_rect(donor, Rect2i(Vector2i.ZERO, donor.get_size()), origin)
	return output
