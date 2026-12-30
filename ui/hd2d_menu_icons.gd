class_name HD2DMenuIcons
extends RefCounted

## Crisp procedural TEXTURE_FILTER_NEAREST pixel-art icons, vignette backdrop,
## and unified Obsidian & Hammered-Amber StyleBox helpers shared by
## PauseMenuUI (OverworldPauseMenu) and BagUI (BagPopup).

const COL_OBSIDIAN_BG: Color = Color(0.078, 0.086, 0.114, 0.90) # #14161D @ 0.90
const COL_OBSIDIAN_DEEP: Color = Color(0.055, 0.062, 0.088, 0.94)
const COL_OBSIDIAN_CARD: Color = Color(0.102, 0.112, 0.148, 0.90)
const COL_OBSIDIAN_CARD_HI: Color = Color(0.165, 0.145, 0.112, 0.95)
const COL_GOLD_BORDER: Color = Color(0.784, 0.608, 0.294, 0.92) # #C89B4B
const COL_GOLD_MUTED: Color = Color(0.540, 0.435, 0.260, 0.58)
const COL_AMBER_FOCUS: Color = Color(1.0, 0.722, 0.302, 1.0)    # #FFB84D
const COL_IVORY: Color = Color(0.961, 0.937, 0.902, 1.0)        # #F5EFE6
const COL_MUTED_TEXT: Color = Color(0.760, 0.725, 0.655, 0.92)
const COL_HP_GREEN: Color = Color(0.32, 0.86, 0.46, 1.0)
const COL_HP_YELLOW: Color = Color(0.96, 0.78, 0.24, 1.0)
const COL_HP_RED: Color = Color(0.90, 0.32, 0.28, 1.0)
const COL_EXP_BLUE: Color = Color(0.28, 0.76, 0.96, 1.0)

static var _icon_cache: Dictionary = {}
static var _png_icon_cache: Dictionary = {}
static var _vignette_tex: ImageTexture = null
static var _display_font: Font = null


static func get_display_font() -> Font:
	if _display_font != null:
		return _display_font
	if ResourceLoader.exists("res://assets/fonts/pb_esports_display.ttf"):
		var f := ResourceLoader.load("res://assets/fonts/pb_esports_display.ttf") as Font
		if f != null:
			if f is FontFile:
				var ff := f as FontFile
				ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
				ff.hinting = TextServer.HINTING_LIGHT
				ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
				ff.oversampling = 0.0
			_display_font = f
			return _display_font
	return ThemeDB.fallback_font


static func load_hd2d_theme() -> Theme:
	if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
		return ResourceLoader.load("res://ui/amber_hd2d_theme.tres") as Theme
	return null


static func make_panel_style(
	bg: Color = COL_OBSIDIAN_BG,
	border: Color = COL_GOLD_BORDER,
	border_w: int = 1,
	pad_x: int = 6,
	pad_y: int = 5,
	corner: int = 4,
	shadow: bool = true
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(corner)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	if shadow:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
		sb.shadow_size = 3
		sb.shadow_offset = Vector2(0, 2)
	return sb


static func make_vignette_texture() -> ImageTexture:
	## Soft dark cinematic vignette (alpha ~0.36 center -> ~0.58 corners) so the live HD-2D
	## overworld remains clearly visible behind the Split Pause Menu and Pocket Bag!
	if _vignette_tex != null:
		return _vignette_tex
	var w := 64
	var h := 40
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ny := (float(y) / float(h - 1) - 0.5) * 2.0
		for x in range(w):
			var nx := (float(x) / float(w - 1) - 0.5) * 2.0
			var r := clampf(sqrt(nx * nx * 0.72 + ny * ny * 0.85), 0.0, 1.35)
			var a := clampf(0.32 + r * r * 0.22, 0.32, 0.62)
			img.set_pixel(x, y, Color(0.03, 0.035, 0.055, a))
	_vignette_tex = ImageTexture.create_from_image(img)
	return _vignette_tex


static func _load_hd2d_menu_png(res_path: String, size: int = 12) -> ImageTexture:
	var abs_p := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_p):
		return null
	var src := Image.new()
	if src.load(abs_p) != OK:
		return null
	if src.get_width() != size or src.get_height() != size:
		src.resize(size, size, Image.INTERPOLATE_LANCZOS)
		for y in range(size):
			for x in range(size):
				var c := src.get_pixel(x, y)
				if c.a < 0.45:
					src.set_pixel(x, y, Color(0, 0, 0, 0))
				else:
					src.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	return ImageTexture.create_from_image(src)


static func get_menu_icon(icon_id: String, accent: Color = COL_AMBER_FOCUS) -> ImageTexture:
	var id_clean := icon_id.strip_edges().to_lower()
	var key := "%s_%s" % [id_clean, accent.to_html(false)]
	if _icon_cache.has(key):
		return _icon_cache[key] as ImageTexture

	# Prefer authentic 32x32 HD-2D pixel-art item PNGs (zero geometric fallback primitives!)
	const HD2D_MENU_PNG_MAP: Dictionary = {
		"orb": "res://assets/ui/icons/amber_orb.png",
		"orbs": "res://assets/ui/icons/poke_ball.png",
		"medicine": "res://assets/ui/icons/potion.png",
		"potion": "res://assets/ui/icons/potion.png",
		"berries": "res://assets/ui/icons/amber_sitrus_berry.png",
		"berry": "res://assets/ui/icons/amber_sitrus_berry.png",
		"relics": "res://assets/ui/icons/amber_relic.png",
		"relic": "res://assets/ui/icons/amber_relic.png",
		"fossils": "res://assets/ui/icons/ammonite_coil_fossil.png",
		"tm": "res://assets/ui/icons/tm_electric.png",
		"key_items": "res://assets/ui/icons/apex_resonance_key.png",
		"key": "res://assets/ui/icons/apex_resonance_key.png",
		"treasures": "res://assets/ui/icons/fossilized_sap_chunk.png",
		"treasure": "res://assets/ui/icons/fossilized_sap_chunk.png",
		"held_badge": "res://assets/ui/icons/amber_heart.png",
		"bicycle": "res://assets/ui/icons/bicycle.png",
		"bike": "res://assets/ui/icons/bicycle.png",
		"sprocket": "res://assets/ui/icons/amber_drive_sprocket.png",
		"amber_drive_sprocket": "res://assets/ui/icons/amber_drive_sprocket.png",
	}
	if HD2D_MENU_PNG_MAP.has(id_clean):
		var hd_tex := _load_hd2d_menu_png(str(HD2D_MENU_PNG_MAP[id_clean]), 14)
		if hd_tex != null:
			_icon_cache[key] = hd_tex
			return hd_tex

	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.08, 0.09, 0.12, 1.0)
	var gold := Color("#E2B45A")
	var ivory := Color("#F6EFE2")
	var red := Color("#D84A3E")
	var teal := Color("#4CC4D8")
	var green := Color("#54C476")
	var amber := accent

	match icon_id.strip_edges().to_lower():
		"party", "orb", "orbs":
			# Classic Poké Ball / Amber Orb
			_draw_circle_px(img, 5.5, 5.5, 4.6, ink)
			for y in range(2, 10):
				for x in range(2, 10):
					if Vector2(float(x) - 5.5, float(y) - 5.5).length() <= 3.7:
						if y == 5 or y == 6:
							img.set_pixel(x, y, ink)
						elif y < 5:
							img.set_pixel(x, y, red if icon_id == "party" else amber)
						else:
							img.set_pixel(x, y, ivory)
			_fill_rect(img, 5, 5, 2, 2, ivory)
			img.set_pixel(4, 3, Color(1.0, 0.88, 0.80))
		"bag":
			# Expedition Leather Satchel with brass buckle
			_fill_rect(img, 4, 1, 4, 2, gold)
			_fill_rect(img, 5, 2, 2, 1, Color(0, 0, 0, 0))
			_fill_rect(img, 2, 3, 8, 8, ink)
			_fill_rect(img, 3, 4, 6, 6, Color("#965E32"))
			_fill_rect(img, 3, 4, 6, 3, Color("#B47640"))
			_fill_rect(img, 3, 6, 6, 1, ink)
			_fill_rect(img, 5, 6, 2, 2, gold)
		"paleodex", "dex":
			# Paleo-Tech Field Dex slate with amber lens
			_fill_rect(img, 2, 1, 8, 10, ink)
			_fill_rect(img, 3, 2, 6, 8, Color("#8E2C28"))
			_fill_rect(img, 4, 3, 2, 2, teal)
			_fill_rect(img, 4, 6, 4, 3, Color("#24303E"))
			_fill_rect(img, 7, 3, 2, 1, gold)
		"map", "town_map":
			# Folded Parchment Basin Map with amber trail pin
			_fill_rect(img, 1, 2, 10, 8, ink)
			_fill_rect(img, 2, 3, 3, 6, Color("#DECAA0"))
			_fill_rect(img, 5, 3, 2, 6, Color("#C6AF82"))
			_fill_rect(img, 7, 3, 3, 6, Color("#DECAA0"))
			_fill_rect(img, 3, 5, 2, 2, green)
			_fill_rect(img, 7, 4, 2, 2, teal)
			img.set_pixel(6, 5, red)
			img.set_pixel(6, 6, red)
		"campfire", "camp":
			# Warm crackling Kindle Campfire (crossed timber logs + layered amber/gold flame)
			_fill_rect(img, 2, 8, 8, 3, ink)
			_fill_rect(img, 3, 9, 6, 1, Color("#8C582C"))
			img.set_pixel(2, 9, Color("#6A3F1C"))
			img.set_pixel(9, 9, Color("#6A3F1C"))
			img.set_pixel(4, 8, Color("#A86E3A"))
			img.set_pixel(7, 8, Color("#A86E3A"))
			_fill_rect(img, 4, 2, 4, 6, ink)
			_fill_rect(img, 3, 4, 6, 4, ink)
			_fill_rect(img, 5, 2, 2, 2, Color("#F47428"))
			_fill_rect(img, 4, 4, 4, 4, Color("#F48A2A"))
			_fill_rect(img, 5, 5, 2, 3, Color("#FFD84D"))
			img.set_pixel(5, 6, Color("#FFFBE6"))
			img.set_pixel(6, 7, Color("#FFFBE6"))
		"missions", "quest":
			# Kindle Guild Scroll with wax seal
			_fill_rect(img, 2, 1, 8, 10, ink)
			_fill_rect(img, 3, 2, 6, 8, Color("#E8D8B2"))
			_fill_rect(img, 4, 3, 4, 1, Color("#7A5E3B"))
			_fill_rect(img, 4, 5, 4, 1, Color("#7A5E3B"))
			_fill_rect(img, 4, 7, 2, 1, Color("#7A5E3B"))
			_fill_rect(img, 7, 7, 2, 2, red)
		"trainer_card", "card":
			# Hammered-Gold Trainer Pass ID Card
			_fill_rect(img, 1, 2, 10, 8, ink)
			_fill_rect(img, 2, 3, 8, 6, Color("#2B3242"))
			_fill_rect(img, 2, 3, 8, 2, gold)
			_fill_rect(img, 3, 6, 2, 2, ivory)
			_fill_rect(img, 6, 6, 3, 1, gold)
			_fill_rect(img, 6, 8, 2, 1, teal)
		"save":
			# Amber Crystal Data Core / Disk
			_fill_rect(img, 2, 1, 8, 10, ink)
			_fill_rect(img, 3, 2, 6, 8, Color("#2C3B54"))
			_fill_rect(img, 4, 2, 4, 3, ivory)
			_fill_rect(img, 6, 2, 1, 2, ink)
			_fill_rect(img, 4, 6, 4, 3, gold)
		"options", "gear":
			# Brushed Brass Gear
			_draw_circle_px(img, 5.5, 5.5, 3.6, gold)
			for pt in [Vector2i(5, 1), Vector2i(6, 1), Vector2i(5, 10), Vector2i(6, 10), Vector2i(1, 5), Vector2i(1, 6), Vector2i(10, 5), Vector2i(10, 6)]:
				img.set_pixel(pt.x, pt.y, gold)
			_fill_rect(img, 5, 5, 2, 2, ink)
		"medicine", "potion":
			# Glass Medicine Vial tinted with item-specific elixir color!
			_fill_rect(img, 5, 1, 2, 2, gold)
			_fill_rect(img, 4, 3, 4, 2, ink)
			_fill_rect(img, 3, 5, 6, 6, ink)
			_fill_rect(img, 4, 6, 4, 4, amber)
			img.set_pixel(5, 6, ivory)
			img.set_pixel(5, 7, ivory)
		"berries", "berry":
			# Cluster of glowing Mesozoic Berries + leaf
			_fill_rect(img, 5, 1, 3, 2, green)
			_draw_circle_px(img, 4.5, 6.5, 2.6, ink)
			_draw_circle_px(img, 7.5, 6.5, 2.6, ink)
			_draw_circle_px(img, 6.0, 8.2, 2.5, ink)
			_fill_rect(img, 3, 5, 2, 2, amber)
			_fill_rect(img, 7, 5, 2, 2, red)
			_fill_rect(img, 5, 7, 2, 2, amber)
			img.set_pixel(4, 5, ivory)
		"relics", "relic":
			# Faceted Amber Relic Diamond
			for y in range(1, 11):
				var half := 4 - absi(y - 5)
				if half >= 0:
					for x in range(6 - half, 6 + half + 1):
						var is_edge := (x == 6 - half or x == 6 + half or y == 1 or y == 10)
						img.set_pixel(x, y, ink if is_edge else (ivory if (x == 5 and y <= 4) else amber))
		"fossils", "tm":
			# Spiral Ammonite Fossil & Holo-Disc
			_draw_circle_px(img, 5.5, 5.5, 4.5, ink)
			_draw_circle_px(img, 5.5, 5.5, 3.6, Color("#D6C296"))
			_draw_circle_px(img, 5.5, 5.5, 2.1, Color("#8C724E"))
			_fill_rect(img, 5, 5, 2, 2, teal)
		"key_items", "key":
			# Brass Master Key
			_draw_circle_px(img, 4.0, 4.5, 2.8, gold)
			_fill_rect(img, 3, 4, 2, 2, ink)
			_fill_rect(img, 6, 4, 5, 2, gold)
			_fill_rect(img, 8, 6, 1, 2, gold)
			_fill_rect(img, 10, 6, 1, 2, gold)
		"treasures", "treasure":
			# Glowing Fossilized Sap Nugget
			_fill_rect(img, 2, 4, 8, 6, ink)
			_fill_rect(img, 3, 3, 6, 6, gold)
			_fill_rect(img, 4, 4, 4, 4, amber)
			img.set_pixel(4, 4, ivory)
			img.set_pixel(5, 4, ivory)
			img.set_pixel(3, 2, Color("#FFE89C"))
			img.set_pixel(9, 2, Color("#FFE89C"))
		"held_badge":
			# Tiny 8x8 gold relic indicator
			_fill_rect(img, 3, 2, 6, 8, ink)
			_fill_rect(img, 4, 3, 4, 6, amber)
			img.set_pixel(5, 4, ivory)
		"empty_hex":
			# Subtle muted amber-hex empty slot icon
			var hex_col := Color(0.68, 0.56, 0.34, 0.62)
			for y in range(2, 10):
				var half := 3 if (y >= 4 and y <= 7) else (2 if (y == 3 or y == 8) else 1)
				img.set_pixel(5 - half, y, hex_col)
				img.set_pixel(6 + half, y, hex_col)
			for x in range(4, 8):
				img.set_pixel(x, 2, hex_col)
				img.set_pixel(x, 9, hex_col)
		"gender_m":
			# Crisp Gen 5 pixel-art male Mars glyph (no OS emoji box!)
			var mc := Color("#6AC6FF")
			for pt in [
				Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6),
				Vector2i(2, 7), Vector2i(6, 7),
				Vector2i(2, 8), Vector2i(6, 8),
				Vector2i(3, 9), Vector2i(4, 9), Vector2i(5, 9),
				Vector2i(6, 5), Vector2i(7, 4), Vector2i(8, 3),
				Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 4), Vector2i(8, 5),
			]:
				img.set_pixel(pt.x, pt.y, mc)
		"gender_f":
			# Crisp Gen 5 pixel-art female Venus glyph (no OS emoji box!)
			var fc := Color("#FF8CA8")
			for pt in [
				Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2),
				Vector2i(3, 3), Vector2i(7, 3),
				Vector2i(3, 4), Vector2i(7, 4),
				Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5),
				Vector2i(5, 6), Vector2i(5, 7), Vector2i(5, 8), Vector2i(5, 9),
				Vector2i(3, 8), Vector2i(4, 8), Vector2i(6, 8), Vector2i(7, 8),
			]:
				img.set_pixel(pt.x, pt.y, fc)
		"bicycle", "bike":
			# Crisp crimson-and-gold Paleo-Bicycle pixel icon
			_draw_circle_px(img, 2.5, 8.5, 2.2, ink)
			_draw_circle_px(img, 9.5, 8.5, 2.2, ink)
			img.set_pixel(2, 8, ivory)
			img.set_pixel(9, 8, ivory)
			for x in range(3, 9):
				img.set_pixel(x, 6, red)
			img.set_pixel(4, 4, gold)
			img.set_pixel(5, 4, gold)
			img.set_pixel(8, 4, ivory)
			img.set_pixel(9, 4, gold)
			img.set_pixel(8, 5, red)
			img.set_pixel(5, 7, red)
			img.set_pixel(6, 7, gold)
		"sprocket", "amber_drive_sprocket":
			# Crisp golden Amber-Drive Sprocket gear icon
			_draw_circle_px(img, 5.5, 5.5, 4.4, ink)
			_draw_circle_px(img, 5.5, 5.5, 3.4, amber)
			_draw_circle_px(img, 5.5, 5.5, 2.3, gold)
			_draw_circle_px(img, 5.5, 5.5, 1.3, ink)
			for pt in [
				Vector2i(5, 0), Vector2i(6, 0), Vector2i(5, 11), Vector2i(6, 11),
				Vector2i(0, 5), Vector2i(0, 6), Vector2i(11, 5), Vector2i(11, 6),
				Vector2i(1, 1), Vector2i(10, 1), Vector2i(1, 10), Vector2i(10, 10),
			]:
				img.set_pixel(pt.x, pt.y, gold)
		"pokerus_cured":
			# Golden-violet cured Amber-Mark smiley glyph fallback
			var vr := Color("#9254D6")
			_draw_circle_px(img, 5.5, 5.5, 4.8, ink)
			_draw_circle_px(img, 5.5, 5.5, 3.8, vr)
			_draw_circle_px(img, 5.5, 5.5, 2.9, Color("#FFD260"))
			img.set_pixel(4, 4, ink)
			img.set_pixel(7, 4, ink)
			for sx in range(4, 8):
				img.set_pixel(sx, 7, ink)
		_:
			# Fallback golden diamond
			_fill_rect(img, 4, 4, 4, 4, amber)

	var tex := ImageTexture.create_from_image(img)
	_icon_cache[key] = tex
	return tex


static func get_item_icon_path(item_id: String) -> String:
	## Resolves any item, Held Relic, Poké Ball, Fossil, Key Item, Nature Mint, or TM
	## to its crisp nearest-neighbor 24x24 pixel-art PNG in res://assets/ui/icons/.
	var id_l := item_id.strip_edges().to_lower().replace(" ", "_")
	if id_l.is_empty():
		return ""
	# 1. Elemental TM / Move Manuals -> res://assets/ui/icons/tm_<element>.png
	if id_l.begins_with("tm_"):
		var mv_id := id_l.trim_prefix("tm_")
		if GameState != null and GameState.TM_CATALOG.has(id_l):
			mv_id = str((GameState.TM_CATALOG[id_l] as Dictionary).get("move_id", mv_id)).strip_edges().to_lower()
		var mv := MoveDatabase.get_move(mv_id)
		var elem := mv.element_type.strip_edges().to_lower() if mv != null else "normal"
		if elem.is_empty():
			elem = "normal"
		var tm_path := "res://assets/ui/icons/tm_%s.png" % elem
		if FileAccess.file_exists(tm_path) or ResourceLoader.exists(tm_path):
			return tm_path
		return "res://assets/ui/icons/tm_normal.png"
	# 2. Nature Mints -> shared crisp nature_mint.png
	if id_l.ends_with("_mint"):
		var mint_path := "res://assets/ui/icons/nature_mint.png"
		if FileAccess.file_exists(mint_path) or ResourceLoader.exists(mint_path):
			return mint_path
	# 3. Direct 1-to-1 icon file in res://assets/ui/icons/<item_id>.png
	var direct := "res://assets/ui/icons/%s.png" % id_l
	if FileAccess.file_exists(direct) or ResourceLoader.exists(direct):
		return direct
	# 4. Canonical Poké Ball alias normalization
	if PokeBallDatabase.is_ball_item(id_l):
		var norm_ball := PokeBallDatabase.normalize_ball_id(id_l)
		var b_path := "res://assets/ui/icons/%s.png" % norm_ball
		if FileAccess.file_exists(b_path) or ResourceLoader.exists(b_path):
			return b_path
	# 5. Ambree (#494) Evolution Stones, Fossils & Held Items -> crisp 24x24 pixel icon mapping
	const AMBREE_ICON_ALIASES: Dictionary = {
		"fire_stone":    "ember_relic",
		"magma_core":    "molten_core",
		"water_stone":   "tidal_relic",
		"coral_fossil":  "spiral_fossil",
		"thunder_stone": "storm_glass_prism",
		"storm_glass":   "storm_glass_prism",
		"leaf_stone":    "canopy_relic",
		"cycad_frond":   "canopy_relic",
		"ice_stone":     "cryo_shard",
		"permafrost":    "cryo_shard",
		"hard_stone":    "stone_plate",
		"amber_fossil":  "raptor_amber_fossil",
		"amber_core":    "prime_amber",
		"black_belt":    "fist_plate",
		"poison_barb":   "toxic_plate",
		"soft_sand":     "earth_plate",
		"silver_powder": "insect_plate",
		"spell_tag":     "spooky_plate",
		"dragon_scale":  "draco_plate",
		"metal_coat":    "iron_plate",
		"amber_flute":   "bone_flute",
		"dna_splicer":   "amber_splicer",
		"super_splicer": "prime_splicer",
		"amber_reverser": "helix_reverser",
		"dna_reverser":  "helix_reverser",
		"infinite_resonance_splicers": "dna_splicers",
		"slightly_warm_rock": "smooth_rock",
	}
	if id_l == "odd_keystone":
		var ks_path := "res://assets/sprites/items/overworld_hd2d/item_odd_keystone.png"
		if FileAccess.file_exists(ks_path) or ResourceLoader.exists(ks_path):
			return ks_path
	if AMBREE_ICON_ALIASES.has(id_l):
		var a_path := "res://assets/ui/icons/%s.png" % str(AMBREE_ICON_ALIASES[id_l])
		if FileAccess.file_exists(a_path) or ResourceLoader.exists(a_path):
			return a_path
	return ""


static func _load_nearest_png_icon(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _png_icon_cache.has(res_path):
		return _png_icon_cache[res_path] as Texture2D
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is Texture2D:
			_png_icon_cache[res_path] = loaded
			return loaded as Texture2D
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK:
			var itex := ImageTexture.create_from_image(img)
			_png_icon_cache[res_path] = itex
			return itex
	return null


static func get_item_preview_icon(item_id: String, category: String, tint: Color = COL_AMBER_FOCUS) -> Texture2D:
	## Maps any item_id + bag category into a crisp nearest-neighbor pixel-art icon texture
	## (preferring dedicated 24x24 PNGs in res://assets/ui/icons/, with procedural fallback).
	var id_l := item_id.strip_edges().to_lower()
	var icon_path := get_item_icon_path(id_l)
	if not icon_path.is_empty():
		var png_tex := _load_nearest_png_icon(icon_path)
		if png_tex != null:
			return png_tex
	if PokeBallDatabase.is_ball_item(id_l):
		return PokeBallDatabase.get_ball_texture(id_l, false, false)
	if id_l.contains("orb"):
		var orb_c := Color("#E25438")
		if id_l.contains("great"):
			orb_c = Color("#3A86E2")
		elif id_l.contains("ultra"):
			orb_c = Color("#E8B830")
		elif id_l.contains("hollow") or id_l.contains("master"):
			orb_c = Color("#9B5CE6")
		return get_menu_icon("orb", orb_c)
	if id_l.contains("berry") or id_l.contains("honey") or id_l.contains("mulch"):
		return get_menu_icon("berry", tint)
	if id_l.contains("potion") or id_l.contains("revive") or id_l.contains("heal") or id_l.contains("restore") or id_l.contains("nectar") or id_l.contains("mint") or id_l in ["hp_up", "protein", "iron", "calcium", "zinc", "carbos"]:
		var pot_c := Color("#54C476")
		if id_l.contains("super"):
			pot_c = Color("#E86842")
		elif id_l.contains("hyper") or id_l.contains("max"):
			pot_c = Color("#D64A9E")
		elif id_l.contains("heal") or id_l.contains("restore"):
			pot_c = Color("#54D2EC")
		elif id_l.contains("revive") or id_l.contains("nectar"):
			pot_c = Color("#FFB84D")
		elif id_l.contains("mint"):
			pot_c = Color("#58D2C8")
		return get_menu_icon("potion", pot_c)
	if id_l.contains("fossil") or id_l.begins_with("tm_"):
		return get_menu_icon("fossils", Color("#4CC4D8") if id_l.begins_with("tm_") else Color("#D6B472"))
	if id_l.contains("sap_chunk") or category == "TREASURES":
		return get_menu_icon("treasure", Color("#FFB84D"))
	if id_l == "bicycle" or id_l.contains("bike"):
		return get_menu_icon("bicycle", Color("#E25438"))
	if id_l == "amber_drive_sprocket" or id_l.contains("sprocket"):
		return get_menu_icon("sprocket", Color("#FFB84D"))
	if category == "KEY ITEMS":
		return get_menu_icon("key", Color("#E2B45A"))
	if category == "RELICS" or category == "HELD RELICS":
		return get_menu_icon("relic", tint)
	return get_menu_icon("relic", tint)


static func get_pokerus_cured_icon() -> Texture2D:
	if ResourceLoader.exists("res://assets/ui/pokerus_cured_mark.png"):
		var t := ResourceLoader.load("res://assets/ui/pokerus_cured_mark.png") as Texture2D
		if t != null:
			return t
	return get_menu_icon("pokerus_cured", Color("#C47AFF"))


static func make_pokerus_badge_node(pokerus_state: int, pixel_font: Font = null, compact: bool = true) -> Control:
	## Returns a crisp purple 'PKRS' pill for ACTIVE (1), a golden-violet Cured Amber-Mark smiley
	## icon for CURED (2), or null for NONE (0).
	if pokerus_state == 1:
		var pill := PanelContainer.new()
		pill.name = "PokerusActivePill"
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#5A2288")
		sb.border_color = Color("#DC96FF")
		sb.anti_aliasing = false
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		sb.content_margin_left = 3.0 if compact else 4.0
		sb.content_margin_right = 3.0 if compact else 4.0
		sb.content_margin_top = 0.0 if compact else 1.0
		sb.content_margin_bottom = 0.0 if compact else 1.0
		pill.add_theme_stylebox_override("panel", sb)
		var lbl := Label.new()
		lbl.text = "PKRS"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var f := pixel_font if pixel_font != null else get_display_font()
		if f != null:
			lbl.add_theme_font_override("font", f)
		lbl.add_theme_font_size_override("font_size", 4 if compact else 6)
		lbl.add_theme_color_override("font_color", Color("#FCEEFF"))
		lbl.add_theme_color_override("font_shadow_color", Color(0.14, 0.03, 0.24, 0.90))
		lbl.add_theme_constant_override("shadow_offset_x", 1)
		lbl.add_theme_constant_override("shadow_offset_y", 1)
		pill.add_child(lbl)
		return pill
	if pokerus_state == 2:
		var ico := TextureRect.new()
		ico.name = "PokerusCuredMark"
		ico.texture = get_pokerus_cured_icon()
		var sz := 9.0 if compact else 12.0
		ico.custom_minimum_size = Vector2(sz, sz)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return ico
	return null


static var _status_badge_cache: Dictionary = {}

static func make_status_badge_node(raw_status: String, font: Font = null, compact: bool = true) -> Control:
	## Authentic Gen 5 BW2 Pixel-Art Status Condition Micro-Badge (PSN/TOX/BRN/PAR/SLP/FRZ/FNT)
	## Rendered cleanly with a cached nearest-neighbor carved pill ImageTexture (ZERO StyleBoxFlat!).
	var s := raw_status.strip_edges().to_upper()
	if s.is_empty() or s == "0" or s == "NONE" or s == "NULL":
		return null
	var code := s.left(3)
	var bg := Color("#7C3898")
	var hi := Color("#B872DA")
	var txt_col := Color("#FFF8F2")
	match s:
		"FNT", "FAINTED":
			code = "FNT"
			bg = Color("#9E2228")
			hi = Color("#E85858")
		"BURN", "BRN", "1":
			code = "BRN"
			bg = Color("#C44220")
			hi = Color("#F8844A")
		"POISON", "PSN", "2":
			code = "PSN"
			bg = Color("#7E329A")
			hi = Color("#C274E4")
		"BADLY_POISONED", "BADLY POISONED", "TOX", "TOXIC", "3":
			code = "TOX"
			bg = Color("#581878")
			hi = Color("#B05CE0")
		"PARALYSIS", "PAR", "PARALYZED", "4":
			code = "PAR"
			bg = Color("#B48414")
			hi = Color("#FFE05A")
		"SLEEP", "SLP", "ASLEEP", "5":
			code = "SLP"
			bg = Color("#525E74")
			hi = Color("#9AB0D2")
		"FREEZE", "FRZ", "FROZEN", "6":
			code = "FRZ"
			bg = Color("#2C88A8")
			hi = Color("#7CE8FF")
		_:
			code = s.left(3)
			bg = Color("#7A5828")
			hi = Color("#E8B858")

	var cache_key := "%s_%d" % [code, 1 if compact else 0]
	var pill_tex: ImageTexture = _status_badge_cache.get(cache_key, null) as ImageTexture
	if pill_tex == null:
		var pw := 22 if compact else 26
		var ph := 10 if compact else 12
		var img := Image.create(pw, ph, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var ink := Color("#121016")
		var sh := bg.darkened(0.35)
		for y in range(ph):
			for x in range(pw):
				if (x == 0 or x == pw - 1) and (y == 0 or y == ph - 1):
					continue
				if x == 0 or x == pw - 1 or y == 0 or y == ph - 1:
					img.set_pixel(x, y, ink)
				elif y == 1:
					img.set_pixel(x, y, hi)
				elif y == ph - 2:
					img.set_pixel(x, y, sh)
				else:
					img.set_pixel(x, y, bg)
		pill_tex = ImageTexture.create_from_image(img)
		_status_badge_cache[cache_key] = pill_tex

	var wrap := TextureRect.new()
	wrap.name = "StatusBadge_%s" % code
	wrap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wrap.stretch_mode = TextureRect.STRETCH_SCALE
	wrap.custom_minimum_size = Vector2(22.0, 10.0) if compact else Vector2(26.0, 12.0)
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.texture = pill_tex

	var lbl := Label.new()
	lbl.text = code
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.offset_top = -0.5
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f: Font = font if font != null else MesozoicUIStyle.get_pixel_font()
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", 5 if compact else 6)
	lbl.add_theme_color_override("font_color", txt_col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.06, 0.04, 0.08, 0.55))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	wrap.add_child(lbl)
	return wrap


static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y in range(maxi(0, y0), mini(img.get_height(), y0 + h)):
		for x in range(maxi(0, x0), mini(img.get_width(), x0 + w)):
			img.set_pixel(x, y, col)


static func _draw_circle_px(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			if Vector2(float(x) - cx, float(y) - cy).length() <= r:
				img.set_pixel(x, y, col)
