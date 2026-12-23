class_name ZoneBannerRibbon
extends Control

## Sleek Octopath Traveler × Pokémon BW2 HD-2D Zone Location Ribbon & Low-Profile Control Hint Bar.
##  - Zero 4-sided chunky borders: translucent obsidian gradient (alpha 0.78 -> 0.0)
##  - Refined 2px warm amber/gold left accent bar + subtle 1px hairline title/subtitle divider
##  - Tracked-out uppercase display title (#F5EFE6 + 1px shadow) & minimal muted warm-amber subtitle
##  - Smooth 0.35s slide-in from left -> 2.8s hold -> 0.50s fade-out!

const PIXEL_RPG_TITLE_FONT_PATH: String = "res://assets/fonts/pokemon_bw2_bold.ttf"
const PIXEL_RPG_SUB_FONT_PATH: String = "res://assets/fonts/pokemon_bw2_regular.ttf"
const DISPLAY_FONT_PATH: String = "res://assets/fonts/pb_esports_display.ttf"
const DEFAULT_ACCENT: Color = Color("#F4A236")
const TITLE_COLOR: Color = Color("#FFF0C2")     # Bold warm gold-ivory pixel title
const SUBTITLE_COLOR: Color = Color("#EAD8B5")  # Crisp warm sand-cream subtitle
const FRAME_BG_COLOR: Color = Color(0.102, 0.106, 0.125, 0.96) # #1A1B20 carved basalt
const FRAME_BORDER_COLOR: Color = Color("#8C6239")             # Aged bronze frame border

static var _cached_title_font: Font = null
static var _cached_sub_font: Font = null
static var _cached_grad_tex: GradientTexture2D = null
static var _phase_icon_cache: Dictionary = {}
static var _weather_icon_cache: Dictionary = {}
static var _crest_icon_cache: Dictionary = {}

var title_text: String = "BASALT HAVEN"
var subtitle_text: String = "TRIASSIC BASIN"
var accent_color: Color = DEFAULT_ACCENT
var slide_in_sec: float = 0.25
var hold_sec: float = 2.80
var fade_out_sec: float = 0.42
var target_pos: Vector2 = Vector2(8.0, 8.0)
var is_faded_out: bool = false

var _shadow_rect: ColorRect = null
var _frame_panel: Panel = null
var _frame_trim: Control = null
var _grad_rect: TextureRect = null
var _accent_bar: ColorRect = null
var _hairline: TextureRect = null
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _anim_tween: Tween = null


static func get_title_font() -> Font:
	if _cached_title_font != null:
		return _cached_title_font
	_cached_title_font = MesozoicUIStyle.get_title_font()
	return _cached_title_font


static func get_subtitle_font() -> Font:
	if _cached_sub_font != null:
		return _cached_sub_font
	_cached_sub_font = MesozoicUIStyle.get_pixel_font()
	return _cached_sub_font


static var _cached_dialogue_font: Font = null


static func get_dialogue_body_font() -> Font:
	if _cached_dialogue_font != null:
		return _cached_dialogue_font
	var base := HD2DMenuIcons.get_display_font()
	if base != null:
		var fv := FontVariation.new()
		fv.base_font = base
		fv.variation_embolden = 0.0
		fv.variation_opentype = { "wght": 520, "wdth": 100 }
		fv.spacing_glyph = 1
		fv.spacing_space = 2
		_cached_dialogue_font = fv
		return _cached_dialogue_font
	return get_subtitle_font()


static func get_ribbon_gradient_texture(left_alpha: float = 0.78) -> GradientTexture2D:
	if is_equal_approx(left_alpha, 0.78) and _cached_grad_tex != null:
		return _cached_grad_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.54, 0.80, 1.0])
	grad.colors = PackedColorArray([
		Color(0.05, 0.06, 0.09, left_alpha),
		Color(0.05, 0.06, 0.09, left_alpha * 0.78),
		Color(0.05, 0.06, 0.09, left_alpha * 0.30),
		Color(0.05, 0.06, 0.09, 0.0),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 128
	gtex.height = 4
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.0, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	if is_equal_approx(left_alpha, 0.78):
		_cached_grad_tex = gtex
	return gtex


static func _make_hairline_texture(col: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	grad.colors = PackedColorArray([
		Color(col.r, col.g, col.b, 0.42),
		Color(col.r, col.g, col.b, 0.16),
		Color(col.r, col.g, col.b, 0.0),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 96
	gtex.height = 1
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.0, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	return gtex


static func resolve_clean_era_subtitle(era_theme: String, is_fusion_region: bool = false, zone_id: String = "") -> String:
	if is_fusion_region:
		return "FUSION ARCHIPELAGO"
	var z := zone_id.strip_edges().to_lower()
	if z.contains("citadel"):
		return "EPOCH CITADEL"
	match era_theme.strip_edges().to_lower():
		"triassic":
			return "TRIASSIC BASIN"
		"jurassic":
			return "JURASSIC CANOPY"
		"cretaceous":
			return "CRETACEOUS HIGHLANDS"
		_:
			return "KINDLE ISLES"


static func get_phase_icon_texture(phase_name: String) -> ImageTexture:
	## Crisp 9x9 TEXTURE_FILTER_NEAREST pixel-art Sun / Dawn / Dusk / Moon phase glyph
	## rendered discreetly inside the auto-fading Zone Ribbon (zero permanent HUD clutter!).
	var key := phase_name.strip_edges().to_lower()
	if key.is_empty():
		key = "day"
	if _phase_icon_cache.has(key):
		return _phase_icon_cache[key] as ImageTexture

	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match key:
		"night":
			# Cool silver-indigo crescent moon + tiny glowing 1px star
			var m_hi := Color("#D8E6FF")
			var m_mid := Color("#8BA8EE")
			var star := Color("#FFE89A")
			for y in range(1, 8):
				for x in range(1, 8):
					var d1 := Vector2(float(x) - 4.0, float(y) - 4.0).length()
					var d2 := Vector2(float(x) - 5.8, float(y) - 3.3).length()
					if d1 <= 3.1 and d2 >= 2.2:
						img.set_pixel(x, y, m_hi if x <= 3 else m_mid)
			img.set_pixel(7, 1, star)
			img.set_pixel(6, 2, Color(star.r, star.g, star.b, 0.55))
		"dusk":
			# Deep burnt-amber setting half-sun over dark horizon line
			var s_hi := Color("#FFB866")
			var s_mid := Color("#FF8C42")
			var hor := Color("#9E4C32")
			for y in range(2, 7):
				for x in range(2, 7):
					if Vector2(float(x) - 4.0, float(y) - 5.5).length() <= 2.7:
						img.set_pixel(x, y, s_hi if y <= 4 else s_mid)
			for rx in range(1, 8):
				img.set_pixel(rx, 7, hor)
			img.set_pixel(4, 1, s_hi)
		"dawn":
			# Warm peach-gold rising sun peeking above glowing horizon line
			var d_hi := Color("#FFE2B8")
			var d_mid := Color("#FFC48C")
			var hor := Color("#B87A56")
			for y in range(2, 7):
				for x in range(2, 7):
					if Vector2(float(x) - 4.0, float(y) - 5.3).length() <= 2.7:
						img.set_pixel(x, y, d_hi if y <= 4 else d_mid)
			for rx in range(1, 8):
				img.set_pixel(rx, 7, hor)
			for pt in [Vector2i(4, 1), Vector2i(1, 3), Vector2i(7, 3)]:
				img.set_pixel(pt.x, pt.y, d_hi)
		_:
			# Crisp radiant golden sun (Day)
			var sun_hi := Color("#FFF6CC")
			var sun_mid := Color("#FFD25A")
			var ray := Color("#FFB838")
			for y in range(2, 7):
				for x in range(2, 7):
					if Vector2(float(x) - 4.0, float(y) - 4.0).length() <= 2.3:
						img.set_pixel(x, y, sun_hi if (x <= 4 and y <= 4) else sun_mid)
			for pt in [Vector2i(4, 0), Vector2i(4, 8), Vector2i(0, 4), Vector2i(8, 4), Vector2i(1, 1), Vector2i(7, 1), Vector2i(1, 7), Vector2i(7, 7)]:
				img.set_pixel(pt.x, pt.y, ray)

	var tex := ImageTexture.create_from_image(img)
	_phase_icon_cache[key] = tex
	return tex


static func get_weather_icon_texture(weather_id: String) -> ImageTexture:
	## Crisp 9x9 TEXTURE_FILTER_NEAREST pixel-art Ash / Raindrop / Lightning-Amber icon
	## placed cleanly beside the Time-of-Day glyph inside the auto-fading Zone Ribbon.
	var key := weather_id.strip_edges().to_lower()
	if key.is_empty() or key == "clear":
		return null
	if _weather_icon_cache.has(key):
		return _weather_icon_cache[key] as ImageTexture

	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match key:
		"volcanic_ashfall":
			# Smoky grey-charcoal ash cloud + glowing crimson-amber drifting embers
			var ash_hi := Color("#D2C8C2")
			var ash_mid := Color("#8C8280")
			var ember := Color("#FF6A2A")
			var ember_hi := Color("#FFC452")
			for pt in [Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2)]:
				img.set_pixel(pt.x, pt.y, ash_hi if pt.y == 1 else ash_mid)
			for pt in [Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3)]:
				img.set_pixel(pt.x, pt.y, ash_mid)
			for pt in [Vector2i(2, 5), Vector2i(5, 6), Vector2i(7, 5), Vector2i(3, 7)]:
				img.set_pixel(pt.x, pt.y, ember)
			img.set_pixel(4, 5, ember_hi)
			img.set_pixel(6, 7, ash_hi)
		"tropical_rain":
			# Crisp mist-cyan raindrop silhouette with bright specular pixel highlight
			var drop_edge := Color("#3E9BC6")
			var drop_mid := Color("#74DCFF")
			var drop_hi := Color("#E2FAFF")
			var px_map := [
				Vector2i(4, 1),
				Vector2i(4, 2), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3),
				Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4),
				Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5),
				Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6),
				Vector2i(3, 7), Vector2i(4, 7), Vector2i(5, 7),
			]
			for pt: Vector2i in px_map:
				var is_edge: bool = (pt.x == 2 or pt.x == 6 or pt.y == 7)
				img.set_pixel(pt.x, pt.y, drop_edge if is_edge else drop_mid)
			img.set_pixel(3, 4, drop_hi)
			img.set_pixel(3, 5, drop_hi)
		"amber_storm":
			# Golden-amber jagged lightning bolt with electric-cyan static rim
			var bolt_hi := Color("#FFF2A8")
			var bolt_mid := Color("#FFB828")
			var cyan_sp := Color("#54F0FF")
			var bolt_pts := [
				Vector2i(5, 0), Vector2i(4, 1), Vector2i(5, 1),
				Vector2i(3, 2), Vector2i(4, 2),
				Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3),
				Vector2i(4, 4), Vector2i(5, 4),
				Vector2i(3, 5), Vector2i(4, 5),
				Vector2i(2, 6), Vector2i(3, 6),
				Vector2i(2, 7), Vector2i(1, 8),
			]
			for pt in bolt_pts:
				img.set_pixel(pt.x, pt.y, bolt_hi if pt.y <= 3 else bolt_mid)
			img.set_pixel(7, 2, cyan_sp)
			img.set_pixel(1, 4, cyan_sp)
			img.set_pixel(5, 6, cyan_sp)
		"glacial_snow":
			# Crisp 9x9 pixel-art pale-cyan & white alpine snowflake
			var sn_hi := Color("#FFFFFF")
			var sn_mid := Color("#A8ECFF")
			var sn_edge := Color("#54B8E4")
			for pt in [
				Vector2i(4, 0), Vector2i(4, 1), Vector2i(4, 2), Vector2i(4, 3), Vector2i(4, 4), Vector2i(4, 5), Vector2i(4, 6), Vector2i(4, 7), Vector2i(4, 8),
				Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4), Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4), Vector2i(8, 4),
				Vector2i(2, 2), Vector2i(6, 2), Vector2i(2, 6), Vector2i(6, 6),
				Vector2i(1, 1), Vector2i(7, 1), Vector2i(1, 7), Vector2i(7, 7),
			]:
				var is_core: bool = (pt.x == 4 and pt.y == 4) or (absi(pt.x - 4) <= 1 and absi(pt.y - 4) <= 1)
				var is_tip: bool = (pt.x == 0 or pt.x == 8 or pt.y == 0 or pt.y == 8 or (pt.x in [1, 7] and pt.y in [1, 7]))
				img.set_pixel(pt.x, pt.y, sn_hi if is_core else (sn_edge if is_tip else sn_mid))
		_:
			return null

	var tex := ImageTexture.create_from_image(img)
	_weather_icon_cache[key] = tex
	return tex


static func get_elemental_crest_texture(element_name: String) -> ImageTexture:
	## Crisp 9x9 TEXTURE_FILTER_NEAREST Gym Elemental Crest icon replacing outdoor Sun/Raindrop icons indoors!
	var key := element_name.strip_edges().to_lower()
	if key.is_empty():
		key = "rock"
	if _crest_icon_cache.has(key):
		return _crest_icon_cache[key] as ImageTexture

	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: PackedStringArray
	var pal: Dictionary
	match key:
		"water":
			rows = PackedStringArray([
				"000010000",
				"000121000",
				"001232100",
				"012342210",
				"012422210",
				"012222210",
				"001222100",
				"000111000",
				"000000000",
			])
			pal = { "1": Color("#1E4E74"), "2": Color("#46A8E8"), "3": Color("#8CE0FF"), "4": Color("#E6FAFF") }
		"grass":
			rows = PackedStringArray([
				"000001110",
				"000112210",
				"001232210",
				"012322100",
				"012232100",
				"012321000",
				"001110000",
				"010000000",
				"000000000",
			])
			pal = { "1": Color("#1F522B"), "2": Color("#4CC464"), "3": Color("#A6F49C") }
		"electric":
			rows = PackedStringArray([
				"000011100",
				"000123100",
				"001232100",
				"012333210",
				"000123100",
				"001231000",
				"012210000",
				"011100000",
				"000000000",
			])
			pal = { "1": Color("#7A4E10"), "2": Color("#F4B832"), "3": Color("#FFF49C") }
		"fire":
			rows = PackedStringArray([
				"000010000",
				"000121000",
				"001232100",
				"012343210",
				"012343210",
				"012232210",
				"001222100",
				"000111000",
				"000000000",
			])
			pal = { "1": Color("#6E2212"), "2": Color("#E85826"), "3": Color("#F4A236"), "4": Color("#FFF0A6") }
		"poison":
			rows = PackedStringArray([
				"001111100",
				"012232210",
				"123332221",
				"122222221",
				"011222110",
				"001212100",
				"000121000",
				"000111000",
				"000000000",
			])
			pal = { "1": Color("#381C4C"), "2": Color("#9A48DC"), "3": Color("#70F084") }
		"ice":
			rows = PackedStringArray([
				"000010000",
				"001020100",
				"000131000",
				"123343321",
				"000131000",
				"001020100",
				"000010000",
				"000000000",
				"000000000",
			])
			pal = { "1": Color("#2E6E94"), "2": Color("#6AD8F8"), "3": Color("#B6F4FF"), "4": Color("#FFFFFF") }
		"dragon":
			rows = PackedStringArray([
				"001000100",
				"012101210",
				"012313210",
				"001343100",
				"012343210",
				"012232210",
				"001222100",
				"000111000",
				"000000000",
			])
			pal = { "1": Color("#5C1C22"), "2": Color("#D83C38"), "3": Color("#F4B238"), "4": Color("#FFF4AA") }
		"rift":
			rows = PackedStringArray([
				"000010000",
				"000121000",
				"001232100",
				"012343210",
				"012343210",
				"001232100",
				"000121000",
				"000010000",
				"000000000",
			])
			pal = { "1": Color("#2E1448"), "2": Color("#8A3CE0"), "3": Color("#D48CFF"), "4": Color("#FFF2FF") }
		"ice":
			rows = PackedStringArray([
				"000010000",
				"010121010",
				"001232100",
				"012343210",
				"123444321",
				"012343210",
				"001232100",
				"010121010",
				"000010000",
			])
			pal = { "1": Color("#2E6482"), "2": Color("#70C8EE"), "3": Color("#B8EEFF"), "4": Color("#F0FDFF") }
		_:
			# Rock / Ground — Carved Basalt & Amber-Gold Mountain Shield Crest (Warden Taro!)
			rows = PackedStringArray([
				"000111000",
				"001332100",
				"013432210",
				"133432221",
				"123332221",
				"122222211",
				"012222110",
				"001111100",
				"000000000",
			])
			pal = {
				"1": Color("#3A2A1A"),
				"2": Color("#8C6239"),
				"3": Color("#E69B38"),
				"4": Color("#FFE694"),
			}

	for y in range(mini(9, rows.size())):
		for x in range(mini(9, rows[y].length())):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	var tex := ImageTexture.create_from_image(img)
	_crest_icon_cache[key] = tex
	return tex


func setup_banner(
	p_title: String,
	p_subtitle: String,
	p_accent: Color = DEFAULT_ACCENT,
	auto_play: bool = true,
	gym_element: String = ""
) -> void:
	title_text = p_title.strip_edges().to_upper()
	subtitle_text = p_subtitle.strip_edges().to_upper()
	accent_color = Color(p_accent.r, p_accent.g, p_accent.b, 0.96)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	for ch in get_children():
		ch.queue_free()

	var has_sub: bool = not subtitle_text.is_empty()
	var title_font := get_title_font()
	var sub_font := get_subtitle_font()
	var clean_gym_el := gym_element.strip_edges().to_lower()
	var is_gym_banner: bool = not clean_gym_el.is_empty()

	var active_weather := "clear"
	if not is_gym_banner and WeatherManager != null and not WeatherManager.is_interior_muted:
		active_weather = WeatherManager.current_weather
		var cur_zid := str(GameState.current_zone_id).to_lower() if GameState != null else ""
		var is_glacial_zone: bool = (cur_zid in ["frosthearth", "glacier_vault"]) or title_text.contains("FROSTHEARTH") or title_text.contains("GLACIER") or subtitle_text.contains("GLACIAL")
		if active_weather == "tropical_rain" and is_glacial_zone:
			active_weather = "glacial_snow"
	var weather_tex := null if is_gym_banner else get_weather_icon_texture(active_weather)
	var has_weather_icon := weather_tex != null

	var title_font_sz := 12
	var t_px := title_font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_font_sz).x if title_font != null else float(title_text.length()) * 6.4
	var icon_extra_w := 12.0 if has_weather_icon else 0.0
	var title_x := 22.0 + icon_extra_w
	# Smart font scaling on long zone titles so the top-left banner NEVER collides with top-right Medal toasts!
	if title_x + t_px + 10.0 > 206.0:
		title_font_sz = 10
		t_px = title_font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_font_sz).x if title_font != null else float(title_text.length()) * 5.2
	var sub_font_sz := 10
	var s_px := sub_font.get_string_size(subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_font_sz).x if (has_sub and sub_font != null) else (float(subtitle_text.length()) * 4.9 if has_sub else 0.0)
	if has_sub and 9.0 + s_px + 10.0 > 206.0:
		sub_font_sz = 8
		s_px = sub_font.get_string_size(subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_font_sz).x if sub_font != null else float(subtitle_text.length()) * 4.0
		if 9.0 + s_px + 10.0 > 206.0:
			sub_font_sz = 7
			s_px = sub_font.get_string_size(subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_font_sz).x if sub_font != null else float(subtitle_text.length()) * 3.5
	var content_right_w := maxf(title_x + ceilf(t_px), 9.0 + ceilf(s_px))
	var ribbon_w := clampf(content_right_w + 10.0, 96.0, 206.0)
	var ribbon_h := 30.0 if has_sub else 19.0
	custom_minimum_size = Vector2(ribbon_w, ribbon_h)
	size = Vector2(ribbon_w, ribbon_h)

	# 1. Crisp offset drop shadow behind the carved-basalt plate for 100% legibility against green foliage
	_shadow_rect = ColorRect.new()
	_shadow_rect.name = "LocationDropShadow"
	_shadow_rect.color = Color(0.02, 0.025, 0.04, 0.68)
	_shadow_rect.position = Vector2(2.0, 2.0)
	_shadow_rect.size = Vector2(ribbon_w, ribbon_h)
	_shadow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shadow_rect)

	# 2. Carved-Basalt & Aged-Bronze 9-Slice Panel (Crimson-Bronze trim in Extinction Mode!)
	var is_ext_run: bool = ExtinctionManager.is_active()
	_frame_panel = Panel.new()
	_frame_panel.name = "LocationBasaltFrame"
	_frame_panel.position = Vector2.ZERO
	_frame_panel.size = Vector2(ribbon_w, ribbon_h)
	_frame_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze" if is_ext_run else "plaque_slate_row", 0.0, 0.0, 0.0, 0.0)
	)
	add_child(_frame_panel)

	# 2b. Inner hammered-bronze top sheen, recessed inner dark rim & 4 amber-gold corner rivets
	_frame_trim = _BasaltPlateTrim.new()
	_frame_trim.name = "LocationBasaltRivets"
	_frame_trim.position = Vector2.ZERO
	_frame_trim.size = Vector2(ribbon_w, ribbon_h)
	_frame_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame_trim)

	# 2c. Refined 2px warm amber-gold inner left accent bar framed cleanly inside the bronze border
	_accent_bar = ColorRect.new()
	_accent_bar.name = "LeftAccentBar"
	_accent_bar.color = accent_color
	_accent_bar.position = Vector2(3.0, 3.0)
	_accent_bar.size = Vector2(2.0, ribbon_h - 7.0)
	_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_accent_bar)

	var icon_y := 4.0 if has_sub else 5.0
	if is_gym_banner:
		# Indoor Gym Mode: Hide outdoor Sun/Raindrop weather icons completely & display Trial Elemental Crest!
		var crest_icon := TextureRect.new()
		crest_icon.name = "GymElementalCrestIcon"
		crest_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		crest_icon.position = Vector2(9.0, icon_y)
		crest_icon.size = Vector2(9.0, 9.0)
		crest_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crest_icon.texture = get_elemental_crest_texture(clean_gym_el)
		add_child(crest_icon)
	else:
		# Amber Sun/Dawn/Dusk/Moon location phase glyph cleanly framed left of the zone title
		var active_phase := TimeOfDayManager.current_phase if TimeOfDayManager != null else "day"
		var phase_icon := TextureRect.new()
		phase_icon.name = "TimeOfDayPhaseIcon"
		phase_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		phase_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		phase_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		phase_icon.position = Vector2(9.0, icon_y)
		phase_icon.size = Vector2(9.0, 9.0)
		phase_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		phase_icon.texture = get_phase_icon_texture(active_phase)
		add_child(phase_icon)

		# Optional crisp pixel-art Weather icon beside the Time-of-Day glyph (Ashfall / Rain / Amber Storm)
		if has_weather_icon:
			var weather_icon := TextureRect.new()
			weather_icon.name = "WeatherConditionIcon"
			weather_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			weather_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			weather_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			weather_icon.position = Vector2(20.0, icon_y)
			weather_icon.size = Vector2(9.0, 9.0)
			weather_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			weather_icon.texture = weather_tex
			add_child(weather_icon)

	# 3. Bold warm gold-ivory pixel display title with crisp 1px drop shadow
	_title_lbl = Label.new()
	_title_lbl.name = "ZoneTitleLabel"
	_title_lbl.text = title_text
	_title_lbl.position = Vector2(title_x, 2.0 if has_sub else 3.0)
	_title_lbl.size = Vector2(ribbon_w - title_x - 6.0, 13.0)
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.add_theme_font_override("font", title_font)
	_title_lbl.add_theme_font_size_override("font_size", title_font_sz)
	_title_lbl.clip_text = true
	_title_lbl.add_theme_color_override("font_color", TITLE_COLOR)
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.98))
	_title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_title_lbl)

	if has_sub:
		# Crisp 1px aged-bronze/amber hairline divider between title & region subtitle
		_hairline = TextureRect.new()
		_hairline.name = "HairlineDivider"
		_hairline.texture = _make_hairline_texture(Color("#C8924C"))
		_hairline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_hairline.stretch_mode = TextureRect.STRETCH_SCALE
		_hairline.position = Vector2(9.0, 15.5)
		_hairline.size = Vector2(ribbon_w - 16.0, 1.0)
		_hairline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_hairline)

		# Warm sand-cream region subtitle (#EAD8B5) on carved-basalt backing (100% legible over foliage!)
		_sub_lbl = Label.new()
		_sub_lbl.name = "ZoneSubtitleLabel"
		_sub_lbl.text = subtitle_text
		_sub_lbl.position = Vector2(9.0, 16.5)
		_sub_lbl.size = Vector2(ribbon_w - 16.0, 11.0)
		_sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sub_lbl.add_theme_font_override("font", sub_font)
		_sub_lbl.add_theme_font_size_override("font_size", sub_font_sz)
		_sub_lbl.clip_text = true
		_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_sub_lbl.add_theme_color_override("font_color", SUBTITLE_COLOR)
		_sub_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.96))
		_sub_lbl.add_theme_constant_override("shadow_offset_x", 1)
		_sub_lbl.add_theme_constant_override("shadow_offset_y", 1)
		add_child(_sub_lbl)

	if auto_play and is_inside_tree():
		play_entry_animation()
	else:
		position = target_pos
		modulate.a = 1.0
		visible = true


func play_entry_animation() -> void:
	if is_instance_valid(_anim_tween):
		_anim_tween.kill()
	is_faded_out = false
	visible = true
	position = Vector2(-size.x - 16.0, target_pos.y)
	modulate.a = 0.0
	if not is_inside_tree():
		position = target_pos
		modulate.a = 1.0
		return
	_anim_tween = create_tween()
	# Step 1: Slide in from left + fade in simultaneously
	_anim_tween.tween_property(self, "position:x", target_pos.x, slide_in_sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_anim_tween.parallel().tween_property(self, "modulate:a", 1.0, slide_in_sec * 0.85).set_trans(Tween.TRANS_SINE)
	# Step 2: Hold cleanly on screen for 2.8s
	_anim_tween.tween_interval(hold_sec)
	# Step 3: Gracefully fade & glide out left
	_anim_tween.tween_property(self, "modulate:a", 0.0, fade_out_sec).set_trans(Tween.TRANS_SINE)
	_anim_tween.parallel().tween_property(self, "position:x", target_pos.x - 16.0, fade_out_sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	# Step 4: Hide cleanly after fade completes
	_anim_tween.tween_callback(func() -> void:
		is_faded_out = true
		visible = false
	)


func _process(_delta: float) -> void:
	if is_faded_out:
		return
	var photo_on := false
	var cutscene_on := false
	if GameState != null:
		var raw_pm: Variant = GameState.get("is_photo_mode_active")
		if raw_pm is bool:
			photo_on = raw_pm
		var raw_cs: Variant = GameState.get("is_cutscene_active")
		if raw_cs is bool:
			cutscene_on = raw_cs
	var suppressed := (
		MesozoicUIStyle.is_any_dialogue_open()
		or OptionsMenu.is_any_open()
		or (GameState != null and GameState.is_pause_menu_open)
		or photo_on
		or cutscene_on
	)
	visible = not suppressed


static func create_control_hint_bar(
	hint_text: String,
	player_node: Node = null,
	accent: Color = DEFAULT_ACCENT
) -> Control:
	## Low-profile translucent gradient bottom-left control hint strip (zero heavy 4-sided box!).
	## Smoothly dims down to 0.35 opacity while OverworldPlayer is walking so it never competes with pixel art.
	var bar := _ZoneControlHintBar.new()
	bar.setup_hint(hint_text, player_node, accent)
	return bar


class _BasaltPlateTrim extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 10.0 or r.size.y < 8.0:
			return
		# Subtle carved diagonal basalt sheen + inner hammered-bronze top highlight & recessed dark inner hairline
		draw_line(Vector2(2.0, 1.5), Vector2(r.size.x - 2.0, 1.5), Color(0.86, 0.68, 0.38, 0.56), 1.0)
		draw_rect(Rect2(Vector2(2.0, 2.0), r.size - Vector2(4.0, 5.0)), Color(0.04, 0.045, 0.065, 0.72), false, 1.0)
		var gx := 22.0
		while gx < r.size.x - 12.0:
			draw_line(Vector2(gx, 2.5), Vector2(gx + 6.0, r.size.y - 3.5), Color(1.0, 0.94, 0.76, 0.032), 0.8)
			gx += 22.0
		# Ornate bronze corner L-filigree brackets
		var br_c := Color("#D8A656")
		var bl := 5.0
		draw_line(Vector2(1.5, 1.5), Vector2(1.5 + bl, 1.5), br_c, 1.0)
		draw_line(Vector2(1.5, 1.5), Vector2(1.5, 1.5 + bl), br_c, 1.0)
		draw_line(Vector2(r.size.x - 1.5, 1.5), Vector2(r.size.x - 1.5 - bl, 1.5), br_c, 1.0)
		draw_line(Vector2(r.size.x - 1.5, 1.5), Vector2(r.size.x - 1.5, 1.5 + bl), br_c, 1.0)
		draw_line(Vector2(1.5, r.size.y - 2.0), Vector2(1.5 + bl, r.size.y - 2.0), br_c, 1.0)
		draw_line(Vector2(1.5, r.size.y - 2.0), Vector2(1.5, r.size.y - 2.0 - bl), br_c, 1.0)
		draw_line(Vector2(r.size.x - 1.5, r.size.y - 2.0), Vector2(r.size.x - 1.5 - bl, r.size.y - 2.0), br_c, 1.0)
		draw_line(Vector2(r.size.x - 1.5, r.size.y - 2.0), Vector2(r.size.x - 1.5, r.size.y - 2.0 - bl), br_c, 1.0)
		# Faceted amber-gold corner gems (2px bronze-gold + 1px ivory specular pixel)
		var rivet_col := Color("#F4A236")
		var rivet_hi := Color("#FFF6CC")
		for pt in [
			Vector2(1.0, 1.0),
			Vector2(r.size.x - 3.0, 1.0),
			Vector2(1.0, r.size.y - 3.0),
			Vector2(r.size.x - 3.0, r.size.y - 3.0),
		]:
			draw_rect(Rect2(pt, Vector2(2.0, 2.0)), rivet_col)
			draw_rect(Rect2(pt, Vector2(1.0, 1.0)), rivet_hi)


class _ZoneControlHintBar extends PanelContainer:
	var _player_ref: Node = null
	var _idle_timer: float = 0.0
	var _hint_label: Label = null
	var _chips_row: HBoxContainer = null
	var _current_text: String = ""

	func setup_hint(text: String, player_node: Node, _accent: Color) -> void:
		name = "ControlHintRibbon"
		process_mode = Node.PROCESS_MODE_ALWAYS
		if not is_in_group("overworld_hint_bars"):
			add_to_group("overworld_hint_bars")
		_player_ref = player_node
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_anchors_preset(Control.PRESET_CENTER_BOTTOM)

		# Unified Carved-Basalt & Aged-Bronze bordered strip (#1A1B20 fill, #8C6239 border)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.095, 0.100, 0.122, 0.94)
		sb.border_color = Color("#9B6F3E")
		sb.anti_aliasing = false
		sb.border_width_left = 1
		sb.border_width_right = 1
		sb.border_width_top = 1
		sb.border_width_bottom = 2
		sb.set_corner_radius_all(2)
		sb.content_margin_left = 7.0
		sb.content_margin_right = 7.0
		sb.content_margin_top = 2.0
		sb.content_margin_bottom = 2.0
		add_theme_stylebox_override("panel", sb)

		var host := HBoxContainer.new()
		host.name = "HintContentHost"
		host.alignment = BoxContainer.ALIGNMENT_CENTER
		host.add_theme_constant_override("separation", 0)
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(host)

		_chips_row = HBoxContainer.new()
		_chips_row.name = "HintKeycapsRow"
		_chips_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_chips_row.add_theme_constant_override("separation", 3)
		_chips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(_chips_row)

		# Hidden plain Label kept synced for QA getters (HintTextLabel)
		_hint_label = Label.new()
		_hint_label.name = "HintTextLabel"
		_hint_label.visible = false
		_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(_hint_label)

		offset_top = -20.0
		offset_bottom = -4.0
		set_hint_text(text)
		modulate.a = 0.98
		if GameState != null:
			visible = not GameState.is_pause_menu_open
			if not GameState.pause_menu_visibility_changed.is_connected(_on_pause_visibility_changed):
				GameState.pause_menu_visibility_changed.connect(_on_pause_visibility_changed)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 8.0 or r.size.y < 6.0:
			return
		# Inner hammered-bronze top sheen, filigree corner brackets & faceted amber corner rivets
		draw_line(Vector2(3.0, 1.5), Vector2(r.size.x - 3.0, 1.5), Color(0.86, 0.68, 0.38, 0.48), 1.0)
		var br_c := Color("#D8A656")
		draw_line(Vector2(1.5, 1.5), Vector2(5.5, 1.5), br_c, 1.0)
		draw_line(Vector2(r.size.x - 5.5, 1.5), Vector2(r.size.x - 1.5, 1.5), br_c, 1.0)
		var rivet_col := Color("#F4A236")
		var rivet_hi := Color("#FFF6CC")
		for pt in [
			Vector2(1.0, 1.0),
			Vector2(r.size.x - 3.0, 1.0),
			Vector2(1.0, r.size.y - 3.0),
			Vector2(r.size.x - 3.0, r.size.y - 3.0),
		]:
			draw_rect(Rect2(pt, Vector2(2.0, 2.0)), rivet_col)
			draw_rect(Rect2(pt, Vector2(1.0, 1.0)), rivet_hi)

	func _rebuild_keycap_chips(raw_text: String) -> float:
		if not is_instance_valid(_chips_row):
			return 180.0
		for ch in _chips_row.get_children():
			_chips_row.remove_child(ch)
			ch.queue_free()
		var font_sub := ZoneBannerRibbon.get_subtitle_font()
		var normalized := raw_text.replace("·", "•")
		var chunks := normalized.split("•")
		var est_w := 14.0
		var valid_chunks: Array[String] = []
		for raw_c in chunks:
			var sc := raw_c.strip_edges()
			if not sc.is_empty():
				valid_chunks.append(sc)
		# Fit cleanly within 372px even on dense bars (auto-pick 9px or 8px font)
		var fs := 9 if valid_chunks.size() <= 5 else 8
		var key_fs := 8 if fs == 9 else 7
		for idx in range(valid_chunks.size()):
			if idx > 0:
				var sep := Label.new()
				sep.text = "◆"
				sep.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if font_sub != null:
					sep.add_theme_font_override("font", font_sub)
				sep.add_theme_font_size_override("font_size", 5)
				sep.add_theme_color_override("font_color", Color("#C89242"))
				_chips_row.add_child(sep)
				est_w += 8.0
			var item := valid_chunks[idx]
			var rb := item.find("]")
			if item.begins_with("[") and rb > 1:
				var key_txt := item.substr(1, rb - 1).strip_edges().to_upper()
				var desc_txt := item.substr(rb + 1).strip_edges()
				var pair := HBoxContainer.new()
				pair.alignment = BoxContainer.ALIGNMENT_CENTER
				pair.add_theme_constant_override("separation", 2)
				pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_chips_row.add_child(pair)

				var kp := PanelContainer.new()
				kp.mouse_filter = Control.MOUSE_FILTER_IGNORE
				kp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				var ksb := StyleBoxFlat.new()
				ksb.bg_color = Color("#101218")
				ksb.border_color = Color("#D89E44")
				ksb.border_width_left = 1
				ksb.border_width_right = 1
				ksb.border_width_top = 1
				ksb.border_width_bottom = 2
				ksb.set_corner_radius_all(1)
				ksb.anti_aliasing = false
				ksb.content_margin_left = 2.5
				ksb.content_margin_right = 2.5
				ksb.content_margin_top = 0.0
				ksb.content_margin_bottom = 0.5
				kp.add_theme_stylebox_override("panel", ksb)
				pair.add_child(kp)

				var kl := Label.new()
				kl.text = key_txt
				kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if font_sub != null:
					kl.add_theme_font_override("font", font_sub)
				kl.add_theme_font_size_override("font_size", key_fs)
				kl.add_theme_color_override("font_color", Color("#FFE89C"))
				kl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.04, 0.96))
				kl.add_theme_constant_override("shadow_offset_x", 1)
				kl.add_theme_constant_override("shadow_offset_y", 1)
				kp.add_child(kl)

				var kw := (font_sub.get_string_size(key_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, key_fs).x if font_sub != null else float(key_txt.length()) * 4.2) + 7.0
				est_w += kw
				if not desc_txt.is_empty():
					var dl := Label.new()
					dl.text = desc_txt
					dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
					if font_sub != null:
						dl.add_theme_font_override("font", font_sub)
					dl.add_theme_font_size_override("font_size", fs)
					dl.add_theme_color_override("font_color", Color("#F2EAD3"))
					dl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.96))
					dl.add_theme_constant_override("shadow_offset_x", 1)
					dl.add_theme_constant_override("shadow_offset_y", 1)
					pair.add_child(dl)
					var dw := (font_sub.get_string_size(desc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if font_sub != null else float(desc_txt.length()) * 4.0) + 3.0
					est_w += dw
			else:
				var pl := Label.new()
				pl.text = item
				pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if font_sub != null:
					pl.add_theme_font_override("font", font_sub)
				pl.add_theme_font_size_override("font_size", fs)
				pl.add_theme_color_override("font_color", Color("#F2EAD3"))
				_chips_row.add_child(pl)
				est_w += (font_sub.get_string_size(item, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if font_sub != null else float(item.length()) * 4.0) + 4.0
		return est_w

	func set_hint_text(new_text: String) -> void:
		if new_text == _current_text and is_instance_valid(_hint_label):
			return
		_current_text = new_text
		if is_instance_valid(_hint_label):
			_hint_label.text = new_text
		var est_w := _rebuild_keycap_chips(new_text)
		var bar_w := clampf(ceilf(est_w) + 6.0, 128.0, 376.0)
		var half_w := roundf(bar_w * 0.5)
		offset_left = -half_w
		offset_right = half_w
		queue_redraw()

	func get_hint_text() -> String:
		return _current_text

	func _exit_tree() -> void:
		if GameState != null and GameState.pause_menu_visibility_changed.is_connected(_on_pause_visibility_changed):
			GameState.pause_menu_visibility_changed.disconnect(_on_pause_visibility_changed)

	func _on_pause_visibility_changed(is_open: bool) -> void:
		var allow_bar := TrainerSettings == null or TrainerSettings.show_control_bar
		visible = allow_bar and not is_open

	func _process(delta: float) -> void:
		if OptionsMenu.is_any_open():
			visible = false
			return
		if TrainerSettings != null and not TrainerSettings.show_control_bar:
			visible = false
			return
		if GameState != null and GameState.is_pause_menu_open:
			visible = false
			return
		if MesozoicUIStyle.is_any_dialogue_open():
			visible = false
			return
		visible = true
		var moving := false
		if is_instance_valid(_player_ref) and "velocity" in _player_ref:
			var vel: Variant = _player_ref.get("velocity")
			if vel is Vector2 and (vel as Vector2).length_squared() > 16.0:
				moving = true
		if moving:
			_idle_timer = 0.0
			modulate.a = move_toward(modulate.a, 0.62, delta * 2.4)
		else:
			_idle_timer += delta
			if _idle_timer >= 0.40:
				modulate.a = move_toward(modulate.a, 0.95, delta * 1.6)
