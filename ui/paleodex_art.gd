extends RefCounted

## Crisp TEXTURE_FILTER_NEAREST pixel-art icons, beveled bronze-and-basalt scrollbar
## styling, and Kindle Isles habitat lookup for PaleodexPopup (res://ui/paleodex_art.gd).

const SPECIES_HABITATS: Dictionary = {
	"kindlony":          "Basalt Haven / Volcanic Ridges",
	"pyrodon":           "Caldera Ascent / Magma Rim",
	"finnyx":            "Tidepool Coast / Ochre Creek",
	"tidalyx":           "Amber Atoll / Basalt Reef",
	"cycylo":            "Cycad Trail / Fernhollow",
	"verdalo":           "Fernwood Canopy / Ancient Grove",
	"velorix":           "Ochre Town / Obsidian Crags",
	"ankylith":          "Amber Spine Pass / Quarry Slopes",
	"pteravolt":         "Storm-Glass Lattice / High Peaks",
	"tricerock":         "Ochre Quarry / Canyon Mesa",
	"spinosurge":        "Cretaceous Delta / Abyssal Coast",
	"cryodon":           "Whitecap Village Ridge / Glacial Trench",
	"ignition_fossil":   "Great Caldera (Triassic)",
	"conduit_fossil":    "Storm-Glass Spire (Jurassic)",
	"extinction_fossil": "K-Pg Crater Rim (Cretaceous)",
	"microrapt":         "Cycad Trail / Sunlit Underbrush",
	"trilobug":          "Ochre Town / Shale Banks",
	"archaoplume":       "Fernwood Canopy / Cliff Roosts",
	"sapshell":          "Bogstilt Marsh / Amber Hollows",
	"amberglow":         "Amber Spine Cavern / Dusk Glades",
	"nectaraptor":       "Fernwood Canopy / Blossom Vines",
	"resinmaw":          "Amber Spine Pass / Fossil Seams",
	"cycadwing":         "Cycad Trail / Sunlit Canopies",
	"gildodon":          "Obsidian Spire / Crystal Vaults",
	"ashenmaw":          "Caldera Flats / Smoldering Ash",
	"monsoodon":         "Basalt Trench / Stormy Shoals",
	"fulgurops":         "Storm-Glass Lattice / Spire Peaks",
	"nautilore":         "Tidepool Atoll / Deep Reefs",
	"thalassor":         "Basalt Trench / Abyssal Currents",
}

static var _cache: Dictionary = {}
static var _scroll_styles: Dictionary = {}


static func get_species_habitat(species_id: String, types: Array, era_tag: String) -> String:
	var key := species_id.strip_edges().to_lower()
	if SPECIES_HABITATS.has(key):
		return str(SPECIES_HABITATS[key])
	var t0 := str(types[0]).strip_edges().to_lower() if not types.is_empty() else ""
	match t0:
		"fire":
			return "Volcanic Ridges / Caldera"
		"water":
			return "Tidepool Coast / Basalt Trench"
		"grass":
			return "Cycad Trail / Fernwood Canopy"
		"electric":
			return "Storm-Glass Lattice / Spire Peaks"
		"rock", "ground":
			return "Ochre Quarry / Amber Spine Pass"
		"ice":
			return "Whitecap Village / Glacial Trench"
		"steel":
			return "Obsidian Spire / Basalt Faults"
		"bug":
			return "Fernwood Underbrush / Amber Glades"
		"flying":
			return "High Crags / Caldera Thermals"
		"dragon":
			return "K-Pg Crater Rim / Ancient Peaks"
		"ghost", "dark":
			return "Ashen Ruins / Obsidian Shadows"
		"poison":
			return "Bogstilt Marsh / Spore Hollows"
		"fairy", "psychic":
			return "Crystal Grotto / Resonance Sanctum"
		_:
			var e := era_tag.strip_edges()
			return ("%s Basin / Kindle Isles" % e) if not e.is_empty() else "Kindle Isles Wilds"


static func format_ability_name(ab_id: String) -> String:
	var clean := ab_id.strip_edges().replace("_", " ")
	if clean.is_empty():
		return ""
	var parts := clean.split(" ", false)
	for i in range(parts.size()):
		parts[i] = parts[i].capitalize()
	return " ".join(parts)


# ==============================================================================
# FIXED-WIDTH 9x9 SPECIES LIST STATUS ICONS
# ==============================================================================

static func get_seen_ball_outline_icon() -> ImageTexture:
	## 9x9 dim/hollow Pokeball outline for SEEN (Uncaught) Paleodex rows.
	if _cache.has("list_seen_ball"):
		return _cache["list_seen_ball"] as ImageTexture
	var rows := PackedStringArray([
		"..11111..",
		".12...21.",
		"12.....21",
		"1..111..1",
		"1112.2111",
		"1..111..1",
		"1.......1",
		".1.....1.",
		"..11111..",
	])
	var pal := {
		"1": Color("#5B5349"), # muted bronze-slate outline
		"2": Color("#7B6F5F"), # subtle top rim highlight
	}
	var tex := _from_rows(rows, pal)
	_cache["list_seen_ball"] = tex
	return tex


static func get_unknown_dashed_icon() -> ImageTexture:
	## 9x9 faint dashed circle placeholder for UNKNOWN (???) Paleodex rows.
	if _cache.has("list_unknown_dash"):
		return _cache["list_unknown_dash"] as ImageTexture
	var rows := PackedStringArray([
		"...111...",
		".1.....1.",
		".........",
		"1.......1",
		"1.......1",
		"1.......1",
		".........",
		".1.....1.",
		"...111...",
	])
	var pal := {
		"1": Color("#46423D"),
	}
	var tex := _from_rows(rows, pal)
	_cache["list_unknown_dash"] = tex
	return tex


static func get_fusion_row_icon(has_custom: bool) -> ImageTexture:
	var key := "list_fusion_c" if has_custom else "list_fusion_p"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var rows := PackedStringArray([
		"....1....",
		"...121...",
		"..12321..",
		".123W321.",
		"123WWW321",
		".123W321.",
		"..12321..",
		"...121...",
		"....1....",
	])
	var pal := {
		"1": Color("#4A2B14") if has_custom else Color("#1D3342"),
		"2": Color("#C97C24") if has_custom else Color("#3A78A8"),
		"3": Color("#F4B83C") if has_custom else Color("#6CD4F8"),
		"W": Color("#FFF8CE") if has_custom else Color("#E8FCFF"),
	}
	var tex := _from_rows(rows, pal)
	_cache[key] = tex
	return tex


static func get_anomaly_row_icon(seen: bool) -> ImageTexture:
	var key := "list_anom_on" if seen else "list_anom_off"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var rows := PackedStringArray([
		"...111...",
		".1122211.",
		".123W321.",
		"123W1W321",
		"12W1W1W21",
		"123W1W321",
		".123W321.",
		".1122211.",
		"...111...",
	])
	var pal := {
		"1": Color("#3A1A4A") if seen else Color("#24222A"),
		"2": Color("#8A3AC8") if seen else Color("#3A3642"),
		"3": Color("#D478FF") if seen else Color("#4C4654"),
		"W": Color("#FFE6FF") if seen else Color("#5E5864"),
	}
	var tex := _from_rows(rows, pal)
	_cache[key] = tex
	return tex


# ==============================================================================
# CRISP 8x8 ACTION CONTROL & ELEMENTAL TYPE PIXEL ICONS
# ==============================================================================

static func get_cry_speaker_icon() -> ImageTexture:
	## 8x8 crisp speaker + sound-wave icon for [C] CRY button.
	if _cache.has("act_cry"):
		return _cache["act_cry"] as ImageTexture
	var rows := PackedStringArray([
		"....1...",
		"...12.3.",
		".1122..3",
		"12222.3.",
		"12222.3.",
		".1122..3",
		"...12.3.",
		"....1...",
	])
	var pal := {
		"1": Color("#7A4F1C"),
		"2": Color("#F4C464"),
		"3": Color("#FFF4C2"),
	}
	var tex := _from_rows(rows, pal)
	_cache["act_cry"] = tex
	return tex


static func get_sprite_spark_icon() -> ImageTexture:
	## 8x8 crisp sparkle/pose icon for [S] SPRITE button.
	if _cache.has("act_sprite"):
		return _cache["act_sprite"] as ImageTexture
	var rows := PackedStringArray([
		"...2....",
		"...3..1.",
		"..232.2.",
		"233W332.",
		"..232...",
		"...3.2..",
		".1.2.32.",
		".....2..",
	])
	var pal := {
		"1": Color("#8C6239"),
		"2": Color("#E2A444"),
		"3": Color("#FFE28A"),
		"W": Color("#FFFFFF"),
	}
	var tex := _from_rows(rows, pal)
	_cache["act_sprite"] = tex
	return tex


static func get_shiny_star_icon(enabled: bool, active: bool) -> ImageTexture:
	var key := "act_shiny_%s_%s" % [str(enabled), str(active)]
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var rows := PackedStringArray([
		"...1....",
		"...2..3.",
		"..121...",
		"122W221.",
		"..121...",
		"...2....",
		".3.1....",
		"........",
	])
	var pal: Dictionary = {}
	if not enabled:
		pal = { "1": Color("#46423D"), "2": Color("#5D574F"), "3": Color("#4E4842"), "W": Color("#6D665C") }
	elif active:
		pal = { "1": Color("#D88218"), "2": Color("#FFD646"), "3": Color("#FFF2A4"), "W": Color("#FFFFFF") }
	else:
		pal = { "1": Color("#9A6524"), "2": Color("#E8B044"), "3": Color("#FFE28A"), "W": Color("#FFF8D4") }
	var tex := _from_rows(rows, pal)
	_cache[key] = tex
	return tex


static func get_type_icon(type_name: String) -> ImageTexture:
	var t := type_name.strip_edges().to_lower()
	var key := "type_ico_%s" % t
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var rows: PackedStringArray
	var pal: Dictionary
	match t:
		"amber":
			rows = PackedStringArray([
				"...22...",
				"..23W2..",
				".123W31.",
				"123WW321",
				"12333221",
				".122221.",
				"..1221..",
				"...11...",
			])
			pal = { "1": Color("#7A3E0A"), "2": Color("#D98218"), "3": Color("#FFBE3B"), "W": Color("#FFF8D2") }
		"fire":
			rows = PackedStringArray([
				"....3...",
				"...23...",
				"..2332..",
				".123W21.",
				".12WW21.",
				".123321.",
				"..1221..",
				"...11...",
			])
			pal = { "1": Color("#8C1E10"), "2": Color("#F0541E"), "3": Color("#FFB636"), "W": Color("#FFF8C8") }
		"water":
			rows = PackedStringArray([
				"...2....",
				"...2....",
				"..232...",
				".12W32..",
				".12W221.",
				".122221.",
				"..1221..",
				"...11...",
			])
			pal = { "1": Color("#14488A"), "2": Color("#3498EC"), "3": Color("#8AE4FF"), "W": Color("#FFFFFF") }
		"grass":
			rows = PackedStringArray([
				".....22.",
				"...223W.",
				"..23332.",
				".123221.",
				".122321.",
				"..1221..",
				".121....",
				"11......",
			])
			pal = { "1": Color("#1A5A28"), "2": Color("#38B24E"), "3": Color("#7EE878"), "W": Color("#E0FFCA") }
		"electric":
			rows = PackedStringArray([
				"....22..",
				"...2W2..",
				"..2W2...",
				".2WW22..",
				"..112W2.",
				"...2W2..",
				"..221...",
				"..1.....",
			])
			pal = { "1": Color("#8E540C"), "2": Color("#F6C424"), "W": Color("#FFFFDC") }
		"rock", "ground":
			rows = PackedStringArray([
				"...11...",
				"..1321..",
				".13W221.",
				"13322211",
				"12221111",
				".122111.",
				"..1111..",
				"........",
			])
			pal = { "1": Color("#4C3824"), "2": Color("#9A7448"), "3": Color("#D4AE74"), "W": Color("#FFF0C8") }
		"steel":
			rows = PackedStringArray([
				"..1221..",
				".13WW31.",
				"13222231",
				"12233221",
				"12233221",
				"12222221",
				".122221.",
				"..1111..",
			])
			pal = { "1": Color("#3A4858"), "2": Color("#8298AE"), "3": Color("#C8DCEB"), "W": Color("#FFFFFF") }
		"ice":
			rows = PackedStringArray([
				"...3....",
				".2.3.2..",
				"..2W2...",
				"33WWW33.",
				"..2W2...",
				".2.3.2..",
				"...3....",
				"........",
			])
			pal = { "2": Color("#48AEE8"), "3": Color("#A8EEFF"), "W": Color("#FFFFFF") }
		"flying":
			rows = PackedStringArray([
				".....33.",
				"...233W.",
				"..2332..",
				".1232...",
				".122.23.",
				"..1.22..",
				".121....",
				"11......",
			])
			pal = { "1": Color("#3E5C8A"), "2": Color("#7EAEE6"), "3": Color("#C4E6FF"), "W": Color("#FFFFFF") }
		"bug":
			rows = PackedStringArray([
				".1....1.",
				"..1221..",
				".123321.",
				"123WW321",
				".123321.",
				".122221.",
				"..1221..",
				"...11...",
			])
			pal = { "1": Color("#364A12"), "2": Color("#7AA824"), "3": Color("#B8E448"), "W": Color("#F0FFB4") }
		"dragon":
			rows = PackedStringArray([
				".2....2.",
				"123..321",
				"123WW321",
				".123321.",
				"..1221..",
				"..1321..",
				"...12...",
				"....1...",
			])
			pal = { "1": Color("#2E2468"), "2": Color("#644CE0"), "3": Color("#A48EFF"), "W": Color("#F4EAFF") }
		"poison":
			rows = PackedStringArray([
				"...22...",
				"..2332..",
				".12W321.",
				".122221.",
				"12232221",
				".122221.",
				"..1221..",
				"...11...",
			])
			pal = { "1": Color("#4C1A64"), "2": Color("#A43EC8"), "3": Color("#E084FF"), "W": Color("#FCE8FF") }
		"dark", "ghost":
			rows = PackedStringArray([
				"...222..",
				"..2331..",
				".232....",
				".232....",
				".232....",
				".2322...",
				"..2332..",
				"...222..",
			])
			pal = { "1": Color("#322248"), "2": Color("#7656A4"), "3": Color("#C6A8F4") }
		_:
			rows = PackedStringArray([
				"...2....",
				"..232...",
				".23W32..",
				"23WWW32.",
				".23W32..",
				"..232...",
				"...2....",
				"........",
			])
			pal = { "2": Color("#B8986E"), "3": Color("#E8D2A8"), "W": Color("#FFF8E8") }
	var tex := _from_rows(rows, pal)
	_cache[key] = tex
	return tex


# ==============================================================================
# BEVELED BRONZE-AND-BASALT SCROLLBAR STYLING
# ==============================================================================

static func apply_bronze_scrollbar(scroll: ScrollContainer) -> void:
	if not is_instance_valid(scroll):
		return
	var vbar := scroll.get_v_scroll_bar()
	if not is_instance_valid(vbar):
		return
	vbar.custom_minimum_size.x = 7.0
	vbar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vbar.add_theme_stylebox_override("scroll", _get_scroll_style("track"))
	vbar.add_theme_stylebox_override("scroll_focus", _get_scroll_style("track"))
	vbar.add_theme_stylebox_override("grabber", _get_scroll_style("thumb"))
	vbar.add_theme_stylebox_override("grabber_highlight", _get_scroll_style("thumb_hi"))
	vbar.add_theme_stylebox_override("grabber_pressed", _get_scroll_style("thumb_hi"))


static func _get_scroll_style(kind: String) -> StyleBox:
	if _scroll_styles.has(kind):
		return _scroll_styles[kind] as StyleBox
	if kind == "track":
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#111217")
		sb.border_color = Color("#4F3923")
		sb.anti_aliasing = false
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(1)
		sb.content_margin_left = 1.0
		sb.content_margin_right = 1.0
		sb.content_margin_top = 1.0
		sb.content_margin_bottom = 1.0
		_scroll_styles[kind] = sb
		return sb

	# Beveled 7x16 carved-bronze scrollbar thumb with subtle center grip bars
	var is_hi := (kind == "thumb_hi")
	var img := Image.create(7, 16, false, Image.FORMAT_RGBA8)
	var c_out := Color("#2B1C0E")
	var c_hi := Color("#FFE28A") if is_hi else Color("#C89852")
	var c_mid := Color("#D88D2C") if is_hi else Color("#8C6239")
	var c_sh := Color("#7E4D14") if is_hi else Color("#4F351C")
	var c_grip := Color("#FFF4C2") if is_hi else Color("#462D16")
	for y in range(16):
		for x in range(7):
			var c := c_mid
			if x == 0 or y == 0 or x == 6 or y == 15:
				c = c_out
			elif x == 1 or y == 1:
				c = c_hi
			elif x == 5 or y == 14:
				c = c_sh
			img.set_pixel(x, y, c)
	# Three carved horizontal thumb grip notches in the center
	for gy in [6, 8, 10]:
		for gx in [2, 3, 4]:
			img.set_pixel(gx, gy, c_grip)
	var tex := ImageTexture.create_from_image(img)
	var st := StyleBoxTexture.new()
	st.texture = tex
	st.texture_margin_left = 2.0
	st.texture_margin_right = 2.0
	st.texture_margin_top = 4.0
	st.texture_margin_bottom = 4.0
	_scroll_styles[kind] = st
	return st


static func _from_rows(rows: PackedStringArray, pal: Dictionary) -> ImageTexture:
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
