extends RefCounted

## Handcrafted 24x24 TEXTURE_FILTER_NEAREST pixel-art emblem generator for all 8
## Kindle Isles Warden Trial Crests (earned multi-tone metallic/mineral sprites +
## locked recessed carved-stone sockets with faint engraved silhouettes), plus
## museum milestone heraldic mini-icons (Battle Tower Trophy & Extinction Seal).

const CREST_SIZE: int = 24
const GLINT_SHADER_PATH: String = "res://assets/shaders/trophy_crest_glint.gdshader"

# Prehistoric flavor inscriptions shown on the Engraved Bronze Nameplate (concise to never clip)
const TRIAL_INSCRIPTIONS: Array[String] = [
	"Obsidian fang split by Triassic magma",
	"Storm-glass bolt forged at the Spire",
	"Volcanic flame tempered in basalt",
	"Amber fork echoing Jurassic ridges",
	"Emerald cycad & golden scarab crest",
	"Gale pinion honed in Storm-Glass skies",
	"Glacial ammonite from Basalt Trench",
	"Crowned dragon-fang of the Caldera",
]

# Sparkle anchor UV per crest (top-right / bright specular zone of each unique silhouette)
const CREST_SPARKLE_UVS: Array[Vector2] = [
	Vector2(0.54, 0.25), # 1: Basalt Fang
	Vector2(0.66, 0.21), # 2: Volt Bolt
	Vector2(0.50, 0.25), # 3: Caldera Flame
	Vector2(0.50, 0.42), # 4: Resonance Fork
	Vector2(0.50, 0.33), # 5: Canopy Scarab
	Vector2(0.70, 0.25), # 6: Tempest Wing
	Vector2(0.50, 0.21), # 7: Abyss Ammonite
	Vector2(0.50, 0.21), # 8: Apex Crown
]

static var _earned_cache: Dictionary = {}
static var _locked_cache: Dictionary = {}
static var _icon_cache: Dictionary = {}
static var _glint_shader: Shader = null


static func get_glint_shader() -> Shader:
	if _glint_shader == null and ResourceLoader.exists(GLINT_SHADER_PATH):
		_glint_shader = ResourceLoader.load(GLINT_SHADER_PATH) as Shader
	return _glint_shader


static func get_inscription(trial_num: int) -> String:
	var idx := clampi(trial_num - 1, 0, TRIAL_INSCRIPTIONS.size() - 1)
	return TRIAL_INSCRIPTIONS[idx]


static func get_sparkle_uv(trial_num: int) -> Vector2:
	var idx := clampi(trial_num - 1, 0, CREST_SPARKLE_UVS.size() - 1)
	return CREST_SPARKLE_UVS[idx]


static func get_crest_texture(trial_num: int, earned: bool) -> ImageTexture:
	var idx := clampi(trial_num, 1, 8)
	if earned:
		if _earned_cache.has(idx):
			return _earned_cache[idx] as ImageTexture
		var tex := _render_crest(idx, true)
		_earned_cache[idx] = tex
		return tex
	if _locked_cache.has(idx):
		return _locked_cache[idx] as ImageTexture
	var ltex := _render_crest(idx, false)
	_locked_cache[idx] = ltex
	return ltex


static func _render_crest(trial_num: int, earned: bool) -> ImageTexture:
	var spec := _get_crest_spec(trial_num)
	var rows: PackedStringArray = spec["rows"] as PackedStringArray
	var pal: Dictionary = spec["palette"] as Dictionary
	var img := Image.create(CREST_SIZE, CREST_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	if earned:
		# First paint exact interior pixels from the handcrafted 24x24 grid
		for y in range(mini(CREST_SIZE, rows.size())):
			var row: String = rows[y]
			for x in range(mini(CREST_SIZE, row.length())):
				var ch := row[x]
				if ch != "." and pal.has(ch):
					img.set_pixel(x, y, pal[ch] as Color)
	else:
		# Recessed carved-stone socket with faint engraved silhouette of this exact crest:
		#   1. Circular/beveled carved-stone recess plaque behind the silhouette
		#   2. Top-left dark undercut shadow + bottom-right faint stone rim highlight
		#   3. Engraved dark hollow matching the exact crest's pixels + subtle bottom-right bevel etch
		var center := Vector2(11.5, 11.5)
		for y in range(CREST_SIZE):
			for x in range(CREST_SIZE):
				var d := Vector2(float(x), float(y)).distance_to(center)
				if d <= 11.1 and d >= 9.6:
					# Carved circular stone bezel ring
					var rim_col := Color("#161519") if (float(x) + float(y) < 23.0) else Color("#302B26")
					img.set_pixel(x, y, rim_col)
				elif d < 9.6:
					# Deep carved basalt socket cavity
					var cavity := Color("#101116")
					if d > 8.4:
						cavity = Color("#0A0B0E") if (float(x) + float(y) < 23.0) else Color("#1D1B1A")
					img.set_pixel(x, y, cavity)

		# Etch the exact silhouette of this crest into the stone socket
		for y in range(mini(CREST_SIZE, rows.size())):
			var row: String = rows[y]
			for x in range(mini(CREST_SIZE, row.length())):
				var ch := row[x]
				if ch == ".":
					continue
				if ch == "O":
					# Engraved outer groove rim: shadow top-left, faint catch-light bottom-right
					var lit := (x + y > 23)
					img.set_pixel(x, y, Color("#2E2A26") if lit else Color("#08090C"))
				elif ch == "W" or ch == "H" or ch == "G":
					# Subtle raised internal relief line in weathered stone
					img.set_pixel(x, y, Color("#252328"))
				else:
					# Recessed silhouette hollow
					img.set_pixel(x, y, Color("#17181E"))

		# Add crisp 1px lower-right relief catch-light on edges transitioning from silhouette -> cavity
		for y in range(1, CREST_SIZE - 1):
			for x in range(1, CREST_SIZE - 1):
				var cur_filled := (y < rows.size() and x < rows[y].length() and rows[y][x] != ".")
				var tl_filled := ((y - 1) < rows.size() and (x - 1) < rows[y - 1].length() and rows[y - 1][x - 1] != ".")
				if not cur_filled and tl_filled:
					var d := Vector2(float(x), float(y)).distance_to(center)
					if d < 9.4:
						img.set_pixel(x, y, Color("#2C2926"))

	return ImageTexture.create_from_image(img)


static func _get_crest_spec(trial_num: int) -> Dictionary:
	# Legend shared across palettes:
	#   . = transparent
	#   O = dark mineral/metallic outline
	#   1 = deep body shadow
	#   2 = primary base metal/mineral
	#   3 = bright bevel / mid-highlight
	#   H = metallic/mineral highlight
	#   A = secondary elemental dark
	#   B = secondary elemental mid
	#   G = bright elemental glow
	#   W = pure specular glint pixel
	match trial_num:
		1:
			# TRIAL I — BASALT EMBLEM (Warden Monty · Rock/Fire)
			# Cracked obsidian-and-amber predator fang mounted in a hammered bronze collar
			return {
				"palette": {
					"O": Color("#120D10"),
					"1": Color("#25232E"), # deep obsidian
					"2": Color("#3D3A4A"), # basalt-obsidian mid
					"3": Color("#5B586C"), # obsidian sheen
					"H": Color("#8A869C"), # cold mineral edge
					"A": Color("#8F4A18"), # hammered bronze / ember dark
					"B": Color("#D6721E"), # molten amber mid
					"G": Color("#F6B438"), # bright amber fissure
					"W": Color("#FFF6C4"), # white-hot specular
				},
				"rows": PackedStringArray([
					"........................",
					"......OOOOOOOOOOOO......",
					".....OABBBBBGGGGBAO.....",
					"....OABBGWWGGGGGBBAO....",
					"....OAAABBBBBBBBAAAO....",
					".....OO1122332211OO.....",
					".....O12233H332211O.....",
					".....O1233GBB22111O.....",
					"......O123GWG2211O......",
					"......O122BGB2211O......",
					".......O122GW211O.......",
					".......O123BGB21O.......",
					"........O12GWG21O.......",
					"........O122BG21O.......",
					".........O123G21O.......",
					".........O122GW1O.......",
					"..........O12BG1O.......",
					"..........O122G1O.......",
					"...........O1231O.......",
					"...........O1221O.......",
					"............O121O.......",
					".............O1O........",
					"..............O.........",
					"........................",
				]),
			}
		2:
			# TRIAL II — VOLT EMBLEM (Warden Winnie · Electric/Steel)
			# Jagged storm-glass lightning crest framed by brushed steel conductor prongs
			return {
				"palette": {
					"O": Color("#0E131B"),
					"1": Color("#304258"), # dark storm-steel
					"2": Color("#54708C"), # brushed steel
					"3": Color("#82A4C4"), # bright steel edge
					"H": Color("#C4E2F8"), # steel specular
					"A": Color("#B86E10"), # deep volt amber
					"B": Color("#F2B81C"), # electric gold
					"G": Color("#FFF056"), # bright lightning yellow
					"W": Color("#FFFFFF"), # arc white core
				},
				"rows": PackedStringArray([
					"........................",
					".............OOOOO......",
					"............OGGGWGO.....",
					"...........OBGGWGGO.....",
					"....OOO...OBGGWGBO......",
					"...O23HO..OBGGGBO..OO...",
					"..O123HO.OBGGWGBO.O3HO..",
					"..O123O.OBGGWGGGOO23HO..",
					"..O12O.OBGGWWGGGGO123O..",
					"...OO.OBGGGGWWGGGGO12O..",
					"......OAAABBBGWGGBO.OO..",
					"..........OABGWGBAO.....",
					".........OABGGWGBO......",
					"....OO..OABGGWGBO.......",
					"...O23OOABGGWGBO..OO....",
					"..O123HOABGWGBAO.O3HO...",
					"..O123O.OAGWGBAO.O23HO..",
					"...O12O.OABGBAO..O123O..",
					"....OO...OAGAO....O12O..",
					".........OABAO.....OO...",
					"........OABAO...........",
					"........OAAO............",
					".........OO.............",
					"........................",
				]),
			}
		3:
			# TRIAL III — CALDERA EMBLEM (Warden Hector · Ground/Fire)
			# Rugged volcanic crater bowl cradling a surging three-tongued magma flame
			return {
				"palette": {
					"O": Color("#140B0A"),
					"1": Color("#2E2220"), # dark basalt bowl
					"2": Color("#523C32"), # volcanic stone mid
					"3": Color("#7D5B44"), # warm basalt rim
					"H": Color("#B6865A"), # stone edge highlight
					"A": Color("#9A1E10"), # deep crimson lava
					"B": Color("#E64C18"), # magma orange
					"G": Color("#FFA828"), # incandescent gold
					"W": Color("#FFF7BC"), # white-hot caldera core
				},
				"rows": PackedStringArray([
					"........................",
					"...........OO...........",
					"..........OGWO..........",
					".........OBGWO..........",
					".....OO..OBGWBO..OO.....",
					"....OBGO.OAGWGO.OGBO....",
					"....OAGBOOBGGWBOOBGO....",
					"...OABGGOABGWWGBOABGO...",
					"...OABGGGBBGWWGGBABGO...",
					"....OABGGGGWWWWGGBAO....",
					"....OABBGGGWWWWGGBAO....",
					".....OABBGWWWWWGBBO.....",
					"....OOAABBGWWWGGBAAOO...",
					"...O3H2OAAABBBBAAAO2HO..",
					"..O23H32OOAAAAAAOO2332O.",
					"..O1233322OOOOOO223321O.",
					"..O1223333222222333221O.",
					"...O12223333333332221O..",
					"....O112222222222211O...",
					".....O1112222222211O....",
					"......OO111111111OO.....",
					"........OOOOOOOOO.......",
					"........................",
					"........................",
				]),
			}
		4:
			# TRIAL IV — RESONANCE EMBLEM (Warden Agatha · Normal/Sound)
			# Hammered-bronze tuning fork cradling a glowing cyan-amber resonance orb & sound arcs
			return {
				"palette": {
					"O": Color("#0D1218"),
					"1": Color("#5E3D1C"), # dark bronze
					"2": Color("#9E6B2E"), # aged bronze
					"3": Color("#DC9E42"), # polished gold-bronze
					"H": Color("#FFE694"), # bronze highlight
					"A": Color("#145874"), # deep cyan wave
					"B": Color("#28A4CC"), # resonance cyan
					"G": Color("#76EEFF"), # bright sonic glow
					"W": Color("#F0FFFF"), # pure crystal glint
				},
				"rows": PackedStringArray([
					"........................",
					"......OOO......OOO......",
					".....O23HO....O23HO.....",
					".....O123O....O123O.....",
					"..OO.O123O.OO.O123O.OO..",
					".OBGOO123OOGGOO123OOGBO.",
					".OAGOO123OGWWGO123OOGAO.",
					"OAGAO.O12OGWWGO23O.OAGAO",
					"OAGAO.O12OBGGGO23O.OAGAO",
					"OAGAO.O123OABO123O.OAGAO",
					".OAGO.O1232OO2323O.OGAO.",
					".OBGO..O12333321O..OGBO.",
					"..OO....O123321O....OO..",
					".........O1231O.........",
					".........O1231O.........",
					".........O1231O.........",
					"........O123H21O........",
					".......O123HH321O.......",
					".......O12233221O.......",
					"........OO1221OO........",
					"..........OOOO..........",
					"........................",
					"........................",
					"........................",
				]),
			}
		5:
			# TRIAL V — CANOPY EMBLEM (Warden Marina · Grass/Bug)
			# Prehistoric emerald cycad fern fronds fanning around a gleaming golden amber-scarab
			return {
				"palette": {
					"O": Color("#0B160E"),
					"1": Color("#164E28"), # deep jungle fern
					"2": Color("#2A8C42"), # cycad emerald
					"3": Color("#5ED068"), # bright frond tip
					"H": Color("#B6F8A8"), # sunlit leaf edge
					"A": Color("#7E4212"), # scarab bronze shadow
					"B": Color("#D88220"), # amber carapace
					"G": Color("#FFD24C"), # golden scarab sheen
					"W": Color("#FFF9D4"), # jewel highlight
				},
				"rows": PackedStringArray([
					"........................",
					"..........OOOO..........",
					".........O2332O.........",
					"....OO..O123H32O..OO....",
					"...O3HO.O122322O.OH3O...",
					"..O233HO.O1232O.OH332O..",
					"..O12332OO1221OO23321O..",
					"...O12332OAAAAO23321O...",
					".OO.O122OABGWGBAO221O.OO",
					"O3H2OO1OABGWWGGBAO1OO2H3",
					"O23321OABGGWWGGGBAO12332",
					".O1233OABGGBBGGGBAO3321O",
					"..O122OABBGBBGGBAO221O..",
					"...OO1OABBGGBGGBAO1OO...",
					"....O12OABBBBBBAO21O....",
					"...O2332OAAABAAO2332O...",
					"...O12332OOAAOO23321O...",
					"....O12232O12O23221O....",
					".....OO122O12O221OO.....",
					".......OO1O12O1OO.......",
					"..........O12O..........",
					"...........OO...........",
					"........................",
					"........................",
				]),
			}
		6:
			# TRIAL VI — TEMPEST EMBLEM (Warden Ingrid · Flying/Electric)
			# Swept pterosaur storm-pinion gale wing with golden wind-talon accents
			return {
				"palette": {
					"O": Color("#0D1520"),
					"1": Color("#244468"), # deep sky slate
					"2": Color("#4682B8"), # tempest blue
					"3": Color("#7EC0EE"), # wind-crest azure
					"H": Color("#C8EEFF"), # frost-gale edge
					"A": Color("#9A6216"), # talon bronze
					"B": Color("#E6A828"), # storm gold
					"G": Color("#FFE876"), # wind sparkle
					"W": Color("#FFFFFF"), # white pinion glint
				},
				"rows": PackedStringArray([
					"........................",
					".................OOOO...",
					"...............OO3HHWO..",
					".............OO233HHWO..",
					"...........OO1233HHWO...",
					".........OO12233HHWO....",
					".......OO12233HHH3O.....",
					".....OO12233HH332O..OO..",
					"....O12233HH3322O.OO3HO.",
					"...O1233HH33221OOO23HHO.",
					"..O123HH33221O.O1233H3O.",
					"..O12333221OO..O12332O..",
					"...O12221OO...O12321O...",
					"....O11OO...OO12211O....",
					"....OABOO..O122321O.....",
					"...OABGWO..O1221OO......",
					"...OABGGO...O11O........",
					"....OABBO....OO.........",
					".....OABGO..............",
					"......OABBO.............",
					".......OAAO.............",
					"........OO..............",
					"........................",
					"........................",
				]),
			}
		7:
			# TRIAL VII — ABYSS EMBLEM (Warden Basil · Water/Ice)
			# Glacial spiral ammonite shell crowned with three jagged abyssal frost-crystals
			return {
				"palette": {
					"O": Color("#0A1220"),
					"1": Color("#163868"), # abyssal trench blue
					"2": Color("#2868B4"), # deep marine sapphire
					"3": Color("#48A8E8"), # glacial azure
					"H": Color("#98E2FF"), # ice ridge highlight
					"A": Color("#2E6A8A"), # frost crystal shadow
					"B": Color("#64CCEE"), # crystal mid
					"G": Color("#C0F4FF"), # ice gleam
					"W": Color("#FFFFFF"), # crystalline specular
				},
				"rows": PackedStringArray([
					"........................",
					"...........OO...........",
					"..........OGWO..........",
					"......OO..OBGO..OO......",
					".....OGWO.OBGO.OGWO.....",
					".....OBGWOABGOOWBGO.....",
					"......OABGGBGGBBAO......",
					"......OO123HH321OO......",
					".....O123HH3333221O.....",
					"....O123H3211123321O....",
					"...O123H321O23H3221O....",
					"...O123321O23WW3221O....",
					"...O12321O23GWG2221O....",
					"...O12321O123321221O....",
					"....O12321OO11O221O.....",
					"....O1223221112211O.....",
					".....O12233322211O......",
					"......O112222211O.......",
					".......OO11111OO........",
					".........OOOOO..........",
					"........................",
					"........................",
					"........................",
					"........................",
				]),
			}
		_:
			# TRIAL VIII — APEX EMBLEM (Warden Ramona · Dragon/Steel)
			# Crowned solar-gold dragon-fang crest cradling a blazing Caldera apex diamond
			return {
				"palette": {
					"O": Color("#140D08"),
					"1": Color("#6A3E10"), # deep imperial bronze
					"2": Color("#B8761A"), # solar gold base
					"3": Color("#F0B432"), # radiant gold
					"H": Color("#FFF29C"), # gilded edge
					"A": Color("#8A1822"), # Worldhearth ruby shadow
					"B": Color("#E43830"), # crimson dragon-core
					"G": Color("#FF9E38"), # molten amber facet
					"W": Color("#FFFCE0"), # apex diamond sparkle
				},
				"rows": PackedStringArray([
					"........................",
					"...........OO...........",
					"..........O3HO..........",
					"....OO...O23HWO...OO....",
					"...O3HO..O23H3O..OH3O...",
					"...O23HO.O1232O.OH32O...",
					"..O1233HO.O23O.OH3321O..",
					"..O123332OO3HO233321O...",
					"...O1233333HH333321O....",
					"...O12233OAGGO33221O....",
					"....O123OABWGO3221O.....",
					"....O123OABWGBO321O.....",
					".....O12OABGBAO21O......",
					".....O123OAAAO321O......",
					"......O1233H3321O.......",
					"......O122333221O.......",
					".......O1233321O........",
					"........O12321O.........",
					".........O131O..........",
					"..........O2O...........",
					"...........O............",
					"........................",
					"........................",
					"........................",
				]),
			}


static func get_battle_tower_icon() -> ImageTexture:
	## Crisp 14x14 pixel-art golden Battle Tower Chalice / Laurel Trophy mini-icon.
	if _icon_cache.has("battle_tower"):
		return _icon_cache["battle_tower"] as ImageTexture
	var rows := PackedStringArray([
		"..............",
		"..OOOOOOOOOO..",
		".O233HHHH332O.",
		"O1O23WWWW32O1O",
		"O1O12333321O1O",
		".OO123HH321OO.",
		"...O123321O...",
		"....O1221O....",
		".....O23O.....",
		".....O12O.....",
		"...OO2332OO...",
		"..O123HH321O..",
		"..OOOOOOOOOO..",
		"..............",
	])
	var pal := {
		"O": Color("#140E0A"),
		"1": Color("#6C4218"),
		"2": Color("#B87624"),
		"3": Color("#F4B236"),
		"H": Color("#FFE68E"),
		"W": Color("#FFFCE0"),
	}
	var tex := _build_from_rows(rows, pal)
	_icon_cache["battle_tower"] = tex
	return tex


static func get_extinction_seal_icon(unlocked: bool) -> ImageTexture:
	## Crisp 14x14 pixel-art Extinction Survivor Crown & Crimson Ribbon Seal (or dark carved stone seal if locked).
	var key := "ext_on" if unlocked else "ext_off"
	if _icon_cache.has(key):
		return _icon_cache[key] as ImageTexture
	var rows := PackedStringArray([
		"..............",
		"......OO......",
		"..OO.O3HO.OO..",
		".O3HO23H3OH3O.",
		".O2333HH3332O.",
		"..O123WW321O..",
		"..O12333321O..",
		"...OOOOOOOO...",
		"...OAABBBBO...",
		"...OABGGBAO...",
		"...OABBBBAO...",
		"...OABOOBAO...",
		"...OO....OO...",
		"..............",
	])
	var pal: Dictionary = {}
	if unlocked:
		pal = {
			"O": Color("#160D0A"),
			"1": Color("#7A4614"),
			"2": Color("#CE8424"),
			"3": Color("#F6BE3A"),
			"H": Color("#FFEE9C"),
			"W": Color("#FFFFFF"),
			"A": Color("#7A1A1E"),
			"B": Color("#C93632"),
			"G": Color("#F4A236"),
		}
	else:
		pal = {
			"O": Color("#0B0C10"),
			"1": Color("#24242B"),
			"2": Color("#38363B"),
			"3": Color("#4C484C"),
			"H": Color("#625C58"),
			"W": Color("#746D66"),
			"A": Color("#221C1E"),
			"B": Color("#342A2C"),
			"G": Color("#4E423A"),
		}
	var tex := _build_from_rows(rows, pal)
	_icon_cache[key] = tex
	return tex


static func _build_from_rows(rows: PackedStringArray, pal: Dictionary) -> ImageTexture:
	var h := rows.size()
	var w := rows[0].length() if h > 0 else 1
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		var row := rows[y]
		for x in range(mini(w, row.length())):
			var ch := row[x]
			if ch != "." and pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	return ImageTexture.create_from_image(img)
