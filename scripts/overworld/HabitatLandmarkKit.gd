class_name HabitatLandmarkKit
extends RefCounted

## 8-Habitat Kindle Isles Pixel-Art Landmark & Visual Identity Kit
## (res://scripts/overworld/HabitatLandmarkKit.gd)
##
## Maps every overworld zone to one of the 8 canonical Kindle Isles habitats:
##   1. triassic_basin    (Fernhollow, Basalt Haven, Routes 1-2)
##   2. volcanic_caldera  (Ashcradle, Caldera Flats, The Worldhearth)
##   3. amber_canopy      (Bogstilt, Amberlink Hub, Cycad Spire, Canopy Basin, Routes 3-4)
##   4. coastal_lagoon    (Ochrebasin, Tideglass Cove, Routes 5-6)
##   5. obsidian_badlands (Sparkcrag, Stormcrest Highlands, Routes 7-8)
##   6. glacial_ridge     (Frosthearth, Route 9)
##   7. sunken_reef       (Drakeperch, Drakeperch Summit, Route 10)
##   8. chrono_ossuary    (Rimwatch Camp, Geyserwind Hall, Epoch Citadel Approach, Obsidian Ossuary, Route 11)
##
## Strictly enforces TEXTURE_FILTER_NEAREST, integer pixel snapping, and Y-sorted props!

const HABITAT_SUBTITLES: Dictionary = {
	"triassic_basin": "TRIASSIC BASIN",
	"volcanic_caldera": "VOLCANIC CALDERA",
	"amber_canopy": "AMBER CANOPY",
	"coastal_lagoon": "COASTAL LAGOON",
	"obsidian_badlands": "OBSIDIAN BADLANDS",
	"glacial_ridge": "GLACIAL RIDGE",
	"sunken_reef": "SUNKEN REEF",
	"chrono_ossuary": "CHRONO-OSSUARY",
}

const HABITAT_ACCENT_COLORS: Dictionary = {
	"triassic_basin": Color("#8CE977"),
	"volcanic_caldera": Color("#FF7B00"),
	"amber_canopy": Color("#FFE14D"),
	"coastal_lagoon": Color("#4ADEDE"),
	"obsidian_badlands": Color("#63E2FF"),
	"glacial_ridge": Color("#B8F2FF"),
	"sunken_reef": Color("#2EC4B6"),
	"chrono_ossuary": Color("#C77DFF"),
}

const HABITAT_PALETTES: Dictionary = {
	"triassic_basin": {
		"ground_a": Color("#38663B"),
		"ground_b": Color("#315B34"),
		"road": Color("#A98E62"),
		"road_border": Color("#6E593A"),
		"conduit": Color("#FFBE3B"),
		"grass": Color("#267834"),
		"cliff": Color("#433C35"),
		"canopy": Color("#1D5927"),
		"water": Color("#2C8EC4"),
		"water_foam": Color("#D8F8FF"),
		"accent": Color("#FFBE3B"),
	},
	"volcanic_caldera": {
		"ground_a": Color("#342A2D"),
		"ground_b": Color("#362B2E"),
		"road": Color("#4B3F42"),
		"road_border": Color("#FF7B00"),
		"conduit": Color("#FF6A1A"),
		"grass": Color("#5C3524"),
		"cliff": Color("#1D1619"),
		"canopy": Color("#3A231E"),
		"water": Color("#D94214"),
		"water_foam": Color("#FFD166"),
		"accent": Color("#FF7B00"),
	},
	"amber_canopy": {
		"ground_a": Color("#2C5432"),
		"ground_b": Color("#25482B"),
		"road": Color("#8D663C"),
		"road_border": Color("#593C1E"),
		"conduit": Color("#FFE14D"),
		"grass": Color("#216834"),
		"cliff": Color("#293622"),
		"canopy": Color("#184422"),
		"water": Color("#635221"),
		"water_foam": Color("#E2BC52"),
		"accent": Color("#FFE14D"),
	},
	"coastal_lagoon": {
		"ground_a": Color("#C9AC77"),
		"ground_b": Color("#BD9E68"),
		"road": Color("#DFC99B"),
		"road_border": Color("#9A7E4E"),
		"conduit": Color("#4ADEDE"),
		"grass": Color("#3D8B62"),
		"cliff": Color("#7F6748"),
		"canopy": Color("#2C6E52"),
		"water": Color("#1EA6C6"),
		"water_foam": Color("#F0FDFF"),
		"accent": Color("#4ADEDE"),
	},
	"obsidian_badlands": {
		"ground_a": Color("#222533"),
		"ground_b": Color("#1B1E2A"),
		"road": Color("#3C4359"),
		"road_border": Color("#63E2FF"),
		"conduit": Color("#63E2FF"),
		"grass": Color("#2B3B54"),
		"cliff": Color("#12141E"),
		"canopy": Color("#1C2236"),
		"water": Color("#1F4B66"),
		"water_foam": Color("#63E2FF"),
		"accent": Color("#63E2FF"),
	},
	"glacial_ridge": {
		"ground_a": Color("#C2DFEE"),
		"ground_b": Color("#B0D1E4"),
		"road": Color("#7A98B0"),
		"road_border": Color("#E6FFF9"),
		"conduit": Color("#63E2FF"),
		"grass": Color("#5A9BB5"),
		"cliff": Color("#3D5B78"),
		"canopy": Color("#497A96"),
		"water": Color("#2EA6C4"),
		"water_foam": Color("#E6FFF9"),
		"accent": Color("#B8F2FF"),
	},
	"sunken_reef": {
		"ground_a": Color("#2E646E"),
		"ground_b": Color("#275660"),
		"road": Color("#6C9496"),
		"road_border": Color("#2EC4B6"),
		"conduit": Color("#2EC4B6"),
		"grass": Color("#247C6E"),
		"cliff": Color("#1B3844"),
		"canopy": Color("#1D5A5C"),
		"water": Color("#1582A8"),
		"water_foam": Color("#A8F9FF"),
		"accent": Color("#2EC4B6"),
	},
	"chrono_ossuary": {
		"ground_a": Color("#231D30"),
		"ground_b": Color("#251E33"),
		"road": Color("#3E3552"),
		"road_border": Color("#C77DFF"),
		"conduit": Color("#9D4EDD"),
		"grass": Color("#3A2B52"),
		"cliff": Color("#120E1B"),
		"canopy": Color("#2A1D3D"),
		"water": Color("#382259"),
		"water_foam": Color("#FFBE3B"),
		"accent": Color("#C77DFF"),
	},
}

static var _tex_frames_cache: Dictionary = {}


static func resolve_canonical_habitat(zone_id: String, biome_palette: String = "", habitat_id: String = "") -> String:
	var z := zone_id.strip_edges().to_lower()
	match z:
		"fernhollow", "basalt_haven", "route_1", "route_2":
			return "triassic_basin"
		"ashcradle", "caldera_flats", "worldhearth_caldera", "fusion_basalt_isles":
			return "volcanic_caldera"
		"bogstilt", "amberlink_hub", "canopy_basin", "fernwood_canopy", "cycad_spire", "route_3", "route_4", "route_rest_canopy", "route_rest_mirewatch", "fusion_verdant_hollow":
			return "amber_canopy"
		"ochrebasin", "ochre_basin", "tideglass_cove", "route_5", "route_6", "fusion_coral_atoll", "fusion_splice_port":
			return "coastal_lagoon"
		"sparkcrag", "sparkcrag_city", "stormcrest_highlands", "route_7", "route_8", "fusion_conduit_spire":
			return "obsidian_badlands"
		"frosthearth", "route_9":
			return "glacial_ridge"
		"drakeperch", "drakeperch_summit", "kpg_central_spire", "route_10", "fusion_abyssal_trench":
			return "sunken_reef"
		"rimwatch_camp", "geyserwind_hall", "epoch_citadel_approach", "epoch_citadel", "obsidian_ossuary", "fusion_apex_sanctum", "route_11":
			return "chrono_ossuary"

	var b := biome_palette.strip_edges().to_lower()
	if b == "volcanic_caldera":
		return "volcanic_caldera"
	if b in ["jurassic_hub", "jurassic_canopy"]:
		return "amber_canopy"
	if b == "prism_coast":
		return "coastal_lagoon"
	if b == "storm_lattice":
		return "obsidian_badlands"
	if b == "glacier_vault":
		return "glacial_ridge"
	if b == "kpg_spire":
		return "sunken_reef"
	if b in ["citadel_obsidian", "umbra_distortion"]:
		return "chrono_ossuary"
	var h := habitat_id.strip_edges().to_lower()
	if HABITAT_PALETTES.has(h):
		return h
	return "triassic_basin"


static func get_habitat_palette(habitat: String) -> Dictionary:
	return (HABITAT_PALETTES.get(habitat, HABITAT_PALETTES["triassic_basin"]) as Dictionary)


static func get_habitat_subtitle(habitat: String) -> String:
	return str(HABITAT_SUBTITLES.get(habitat, "KINDLE ISLES"))


static func get_habitat_accent(habitat: String) -> Color:
	return HABITAT_ACCENT_COLORS.get(habitat, Color("#FFBE3B")) as Color


# ==============================================================================
# PROCEDURAL NEAREST-NEIGHBOR PIXEL-ART LANDMARK SPRITES (1..4 stepped frames)
# ==============================================================================

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _rect_px(img: Image, x0: int, y0: int, w: int, h: int, c: Color) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			_px(img, x, y, c)


static func _ellipse_px(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(int(floorf(cy - ry)) - 1, int(ceilf(cy + ry)) + 2):
		for x in range(int(floorf(cx - rx)) - 1, int(ceilf(cx + rx)) + 2):
			var nx := (float(x) - cx) / maxf(0.5, rx)
			var ny := (float(y) - cy) / maxf(0.5, ry)
			if nx * nx + ny * ny <= 1.0:
				_px(img, x, y, c)


static func _outline_image(img: Image, out_col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var copy := img.duplicate() as Image
	for y in range(h):
		for x in range(w):
			if copy.get_pixel(x, y).a > 0.05:
				continue
			var adj := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and copy.get_pixel(nx, ny).a > 0.25:
					adj = true
					break
			if adj:
				img.set_pixel(x, y, out_col)


static func get_landmark_frames(kind: String) -> Array[ImageTexture]:
	if _tex_frames_cache.has(kind):
		return _tex_frames_cache[kind] as Array[ImageTexture]

	var frames: Array[ImageTexture] = []
	var dark := Color("#110E14")

	match kind:
		"ginkgo_wind_wheel":
			# Spinning timber-and-copper wind-wheel (4 stepped frames)
			for f in range(4):
				var img := Image.create(28, 36, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				# Timber mast + stone base
				_rect_px(img, 10, 29, 8, 5, Color("#6E655A"))
				_rect_px(img, 11, 28, 6, 2, Color("#968C7D"))
				_rect_px(img, 12, 13, 4, 16, Color("#7A4F2B"))
				_rect_px(img, 13, 13, 2, 16, Color("#A46E3C"))
				# 4 rotating copper-and-canvas sails
				var base_ang := float(f) * (PI * 0.25)
				for b in range(4):
					var ang := base_ang + float(b) * (PI * 0.5)
					for r in range(2, 11):
						var sx := int(roundf(14.0 + cos(ang) * float(r)))
						var sy := int(roundf(12.0 + sin(ang) * float(r)))
						_px(img, sx, sy, Color("#D89F48") if r < 5 else Color("#F5E6C4"))
						var px2 := int(roundf(14.0 + cos(ang + 0.18) * float(r)))
						var py2 := int(roundf(12.0 + sin(ang + 0.18) * float(r)))
						if r >= 4:
							_px(img, px2, py2, Color("#D9C598"))
				_ellipse_px(img, 14.0, 12.0, 2.5, 2.5, Color("#FFBE3B"))
				_px(img, 14, 12, Color("#FFF6C4"))
				_outline_image(img, dark)
				frames.append(ImageTexture.create_from_image(img))

		"amber_boulder":
			var img := Image.create(24, 20, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_ellipse_px(img, 12.0, 12.0, 9.5, 6.2, Color("#4D494B"))
			_ellipse_px(img, 11.0, 10.0, 7.5, 4.5, Color("#6B6462"))
			_ellipse_px(img, 9.5, 8.5, 4.0, 2.0, Color("#8D857E"))
			# Glowing amber vein crack (#FFBE3B / #FFF6C4)
			for p in [Vector2i(7, 12), Vector2i(8, 11), Vector2i(9, 11), Vector2i(10, 10), Vector2i(11, 11), Vector2i(12, 12), Vector2i(13, 12), Vector2i(14, 11), Vector2i(15, 10), Vector2i(16, 10)]:
				_px(img, p.x, p.y, Color("#FFBE3B"))
			for p in [Vector2i(10, 10), Vector2i(13, 12), Vector2i(15, 10)]:
				_px(img, p.x, p.y, Color("#FFF6C4"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"fern_thicket":
			var img := Image.create(26, 22, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_ellipse_px(img, 13.0, 15.0, 10.0, 4.5, Color("#174720"))
			for dx in [-7, -4, 0, 4, 7]:
				var h_off := 3 if absi(dx) >= 6 else (1 if absi(dx) >= 3 else 0)
				_ellipse_px(img, 13.0 + float(dx), 11.0 + float(h_off), 4.0, 4.5, Color("#267532"))
				_ellipse_px(img, 13.0 + float(dx), 9.0 + float(h_off), 2.5, 2.2, Color("#56B847"))
				_px(img, 13 + dx, 7 + h_off, Color("#A8F078"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"rope_bridge_post":
			var img := Image.create(24, 18, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 3, 5, 3, 11, Color("#7A4F2B"))
			_rect_px(img, 18, 5, 3, 11, Color("#7A4F2B"))
			_rect_px(img, 4, 5, 1, 10, Color("#B47A44"))
			_rect_px(img, 19, 5, 1, 10, Color("#B47A44"))
			for x in range(6, 18):
				var sag := 1 if (x >= 9 and x <= 14) else 0
				_px(img, x, 8 + sag, Color("#D9B878"))
				_px(img, x, 12 + sag, Color("#C49A58"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"magma_vent":
			# Glowing volcanic magma vent with 4-frame pulsing heat shimmer
			for f in range(4):
				var img := Image.create(24, 20, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_ellipse_px(img, 12.0, 13.0, 9.5, 5.2, Color("#2B2023"))
				_ellipse_px(img, 12.0, 12.0, 7.5, 3.8, Color("#46353A"))
				var glow_r := 4.4 if (f % 2 == 0) else 5.2
				_ellipse_px(img, 12.0, 12.0, glow_r, glow_r * 0.55, Color("#E64212"))
				_ellipse_px(img, 12.0, 12.0, glow_r * 0.58, glow_r * 0.30, Color("#FFD166"))
				# Animated rising heat shimmer wisps
				var sy := 6 - (f % 3)
				_px(img, 10 + (f % 2), sy, Color("#FF7B00", 0.78))
				_px(img, 14 - (f % 2), sy + 2, Color("#FFD166", 0.72))
				_outline_image(img, dark)
				frames.append(ImageTexture.create_from_image(img))

		"obsidian_monolith":
			var img := Image.create(20, 38, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			for y in range(4, 35):
				var half_w := clampi(int(roundf(1.0 + float(y - 4) * 0.24)), 1, 7)
				for x in range(10 - half_w, 10 + half_w + 1):
					var col := Color("#1E1824") if x > 10 else Color("#342A3E")
					if x == 10 - half_w:
						col = Color("#574868")
					_px(img, x, y, col)
			# Glowing volcanic amber runes etched down center
			for ry in [11, 12, 15, 16, 17, 21, 22, 26, 27]:
				_px(img, 10, ry, Color("#FF7B00"))
			for ry2 in [12, 16, 22]:
				_px(img, 9, ry2, Color("#FFD166"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"warden_brazier":
			# Carved bronze Warden brazier with 4-frame flickering flame cup
			for f in range(4):
				var img := Image.create(18, 28, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_rect_px(img, 5, 22, 8, 4, Color("#6A4726"))
				_rect_px(img, 7, 14, 4, 9, Color("#8C6239"))
				_rect_px(img, 8, 14, 2, 9, Color("#C49354"))
				_rect_px(img, 4, 11, 10, 4, Color("#8C6239"))
				_rect_px(img, 5, 11, 8, 2, Color("#E2B066"))
				# Animated flame tongue
				var sw := -1 if (f == 1) else (1 if (f == 3) else 0)
				_ellipse_px(img, 9.0, 8.5, 3.6, 3.2, Color("#FF4D00"))
				_ellipse_px(img, 9.0 + float(sw), 7.0, 2.2, 2.6, Color("#FFBE3B"))
				_px(img, 9 + sw, 5, Color("#FFF6C4"))
				_px(img, 9, 8, Color("#FFF6C4"))
				_outline_image(img, dark)
				frames.append(ImageTexture.create_from_image(img))

		"resin_cycad_trunk":
			# Giant ringed cycad trunk dripping glowing #FFE14D amber resin (4 frames)
			for f in range(4):
				var img := Image.create(28, 40, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_rect_px(img, 10, 16, 8, 21, Color("#5A3E24"))
				for y in range(18, 36, 3):
					_rect_px(img, 10, y, 8, 1, Color("#7D5836"))
				# Lush palm frond crown
				_ellipse_px(img, 14.0, 12.0, 11.0, 5.5, Color("#1D5E29"))
				_ellipse_px(img, 14.0, 9.5, 9.0, 4.0, Color("#348C3C"))
				_ellipse_px(img, 14.0, 8.0, 5.0, 2.0, Color("#78D45A"))
				# Glowing resin streak + falling droplet
				_rect_px(img, 12, 18, 2, 6, Color("#FFE14D"))
				_px(img, 12, 19, Color("#FFF6C4"))
				var drop_y := 25 + f * 3
				_rect_px(img, 12, drop_y, 2, 2, Color("#FFE14D"))
				_px(img, 12, drop_y, Color("#FFF6C4"))
				_outline_image(img, dark)
				frames.append(ImageTexture.create_from_image(img))

		"sap_lantern_post":
			var img := Image.create(16, 30, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 6, 10, 3, 18, Color("#6E4826"))
			_rect_px(img, 7, 10, 1, 18, Color("#9A693C"))
			_rect_px(img, 6, 7, 7, 2, Color("#8C5D32"))
			# Glowing amber sap lantern hanging at right
			_rect_px(img, 10, 9, 4, 6, Color("#FFE14D"))
			_rect_px(img, 11, 10, 2, 4, Color("#FFF8CE"))
			_rect_px(img, 10, 9, 4, 1, Color("#6A4726"))
			_rect_px(img, 10, 15, 4, 1, Color("#6A4726"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"ribcage_arch":
			# Sun-bleached prehistoric ribcage arch framing Coastal Lagoon beachline
			var img := Image.create(54, 34, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			var bone_d := Color("#B8A586")
			var bone_m := Color("#E6DAC2")
			var bone_h := Color("#FFF9EA")
			for rib_off in [-6, 0, 6]:
				for t_i in range(28):
					var ang := PI + (float(t_i) / 27.0) * PI
					var rx := 27.0 + cos(ang) * (20.0 + float(rib_off) * 0.45)
					var ry := 29.0 + sin(ang) * (22.0 + float(rib_off) * 0.25)
					_ellipse_px(img, rx, ry, 2.2, 2.0, bone_m if rib_off == 0 else bone_d)
					if sin(ang) < -0.45:
						_px(img, int(roundf(rx)), int(roundf(ry)) - 1, bone_h)
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"tidepool_rock":
			var img := Image.create(28, 20, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_ellipse_px(img, 14.0, 11.0, 12.0, 6.5, Color("#B59663"))
			_ellipse_px(img, 14.0, 10.5, 9.0, 4.5, Color("#D8BE8C"))
			_ellipse_px(img, 14.0, 11.0, 6.5, 3.0, Color("#2EC4D6"))
			_ellipse_px(img, 12.5, 10.0, 2.5, 1.0, Color("#C6FBFF"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"dark_glass_spire":
			var img := Image.create(22, 38, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			for y in range(3, 35):
				var hw := clampi(int(roundf(1.0 + float(y - 3) * 0.25)), 1, 8)
				for x in range(11 - hw, 11 + hw + 1):
					var col := Color("#161926") if x > 11 else Color("#282F47")
					if x == 11 - hw + 1:
						col = Color("#63E2FF") if (y % 4 == 0) else Color("#4C5D82")
					_px(img, x, y, col)
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"storm_lightning_rod":
			# Crackling storm-glass lightning rod (4 stepped frames)
			for f in range(4):
				var img := Image.create(20, 36, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_rect_px(img, 6, 29, 8, 4, Color("#3A4154"))
				_rect_px(img, 8, 8, 4, 22, Color("#4D5970"))
				_rect_px(img, 9, 8, 2, 22, Color("#8CA3C4"))
				_ellipse_px(img, 10.0, 6.0, 3.0, 3.0, Color("#63E2FF"))
				_px(img, 10, 6, Color("#FFFFFF"))
				# Stepped static electric arcs
				var ax := 4 if (f % 2 == 0) else 15
				var ay := 9 + (f % 3) * 4
				for s in range(4):
					_px(img, ax + (s if ax < 10 else -s), ay + (s % 2), Color("#63E2FF"))
				_px(img, ax + (2 if ax < 10 else -2), ay, Color("#FFF6C4"))
				_outline_image(img, dark)
				frames.append(ImageTexture.create_from_image(img))

		"trading_banner":
			var img := Image.create(16, 30, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 7, 4, 2, 24, Color("#8C6239"))
			_rect_px(img, 4, 6, 8, 2, Color("#C49354"))
			_rect_px(img, 5, 8, 6, 12, Color("#8A2432"))
			_rect_px(img, 6, 9, 4, 9, Color("#C43648"))
			_rect_px(img, 7, 11, 2, 4, Color("#FFBE3B"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"ice_crystal_pillar":
			var img := Image.create(20, 36, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			for y in range(4, 34):
				var hw := clampi(int(roundf(1.0 + float(y - 4) * 0.22)), 1, 7)
				for x in range(10 - hw, 10 + hw + 1):
					var col := Color("#54B8DE") if x > 10 else Color("#A2ECFF")
					if x == 10 - hw + 1:
						col = Color("#E6FFF9")
					_px(img, x, y, col)
			_outline_image(img, Color("#1D394F"))
			frames.append(ImageTexture.create_from_image(img))

		"geothermal_spring":
			# Steaming turquoise hot-spring pocket (4 frames)
			for f in range(4):
				var img := Image.create(34, 24, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_ellipse_px(img, 17.0, 15.0, 14.5, 6.5, Color("#566A7A"))
				_ellipse_px(img, 17.0, 14.5, 11.5, 4.8, Color("#2CC4D6"))
				_ellipse_px(img, 17.0, 14.5, 7.5, 2.8, Color("#8EF5FF"))
				# Rising pixel steam curls
				for i in range(3):
					var sx := 11 + i * 6 + ((f + i) % 2)
					var sy := 10 - ((f * 2 + i * 2) % 7)
					_rect_px(img, sx, sy, 2, 2, Color("#E6FFF9", 0.78))
				_outline_image(img, Color("#243A4A"))
				frames.append(ImageTexture.create_from_image(img))

		"hearth_shelter":
			var img := Image.create(44, 34, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 8, 16, 4, 15, Color("#6E4826"))
			_rect_px(img, 32, 16, 4, 15, Color("#6E4826"))
			_rect_px(img, 12, 17, 20, 13, Color("#3B2B22"))
			# Snow-capped pitched timber roof
			for y in range(5, 17):
				var inset := maxi(0, (15 - y))
				_rect_px(img, 4 + inset, y, 36 - inset * 2, 1, Color("#E6FFF9") if y < 12 else Color("#8C5D32"))
			# Warm glowing hearth ember inside
			_ellipse_px(img, 22.0, 26.0, 4.5, 2.5, Color("#FF7B00"))
			_ellipse_px(img, 22.0, 25.0, 2.2, 1.5, Color("#FFF3B0"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"coral_terrace":
			var img := Image.create(28, 22, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_ellipse_px(img, 14.0, 16.0, 11.0, 4.0, Color("#2B5C68"))
			_ellipse_px(img, 9.0, 11.0, 4.5, 5.0, Color("#FF6B8B"))
			_ellipse_px(img, 15.0, 9.0, 4.0, 5.5, Color("#FFD166"))
			_ellipse_px(img, 20.0, 12.0, 4.2, 4.5, Color("#2EC4B6"))
			_px(img, 9, 8, Color("#FFC2D1"))
			_px(img, 15, 6, Color("#FFF6C4"))
			_px(img, 20, 9, Color("#A8FFF4"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"kelp_arch":
			# Bioluminescent swaying kelp arch (4 frames)
			for f in range(4):
				var img := Image.create(44, 32, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				var sw := -1.0 if (f == 1) else (1.0 if (f == 3) else 0.0)
				for t_i in range(26):
					var ang := PI + (float(t_i) / 25.0) * PI
					var kx := 22.0 + cos(ang) * 16.5 + sw * (1.0 - absf(cos(ang)))
					var ky := 28.0 + sin(ang) * 21.0
					_ellipse_px(img, kx, ky, 2.6, 2.2, Color("#1A8C82"))
					if t_i % 3 == 0:
						_px(img, int(roundf(kx)), int(roundf(ky)), Color("#63E2FF"))
				_outline_image(img, dark)
				frames.append(ImageTexture.create_from_image(img))

		"waterfall_backdrop":
			# Cascading waterfall crest (4 stepped frames)
			for f in range(4):
				var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_rect_px(img, 4, 2, 24, 28, Color("#1B84B0"))
				for x in [7, 12, 18, 23]:
					for y in range(2, 28):
						if ((y + f * 3 + x) % 6) < 2:
							_px(img, x, y, Color("#8EF5FF"))
							_px(img, x + 1, y, Color("#E6FDFF"))
				# Foaming crest & plunge spray
				_rect_px(img, 4, 2, 24, 3, Color("#E6FDFF"))
				_ellipse_px(img, 16.0, 28.0, 12.0 + float(f % 2), 3.0, Color("#D8FAFF"))
				_outline_image(img, Color("#0E364A"))
				frames.append(ImageTexture.create_from_image(img))

		"reef_watchtower":
			var img := Image.create(28, 44, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 7, 14, 14, 27, Color("#567078"))
			_rect_px(img, 8, 14, 5, 27, Color("#7A98A0"))
			_rect_px(img, 5, 10, 18, 5, Color("#465D66"))
			_rect_px(img, 5, 8, 4, 3, Color("#7A98A0"))
			_rect_px(img, 12, 8, 4, 3, Color("#7A98A0"))
			_rect_px(img, 19, 8, 4, 3, Color("#7A98A0"))
			# Glowing teal reef beacon lantern
			_ellipse_px(img, 14.0, 7.0, 3.0, 3.0, Color("#2EC4B6"))
			_px(img, 14, 6, Color("#E6FFF9"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"titan_skull":
			# Colossal fossilized titan skull with glowing amber eye sockets!
			var img := Image.create(52, 36, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			var b_dark := Color("#8B7E6D")
			var b_mid := Color("#C9BDA8")
			var b_hi := Color("#EFE7D6")
			# Swept cranial crest & horn ridges
			_ellipse_px(img, 26.0, 15.0, 19.0, 11.0, b_mid)
			_ellipse_px(img, 26.0, 12.0, 15.0, 7.5, b_hi)
			# Sweeping twin horns
			for s_x in [-1.0, 1.0]:
				for step in range(9):
					_ellipse_px(img, 26.0 + s_x * (14.0 + float(step)), 12.0 - float(step) * 0.9, 2.8 - float(step) * 0.16, 2.5 - float(step) * 0.14, b_mid if step > 3 else b_hi)
			# Snout & jaw fangs
			_ellipse_px(img, 26.0, 24.0, 12.0, 6.5, b_mid)
			_rect_px(img, 16, 27, 20, 4, b_dark)
			for fx in [18, 22, 26, 30, 34]:
				_rect_px(img, fx, 28, 2, 4, b_hi)
			# Deep shadowed eye sockets with glowing #FFBE3B / #9D4EDD amber-chrono core
			_ellipse_px(img, 18.0, 17.0, 3.8, 3.2, Color("#171022"))
			_ellipse_px(img, 34.0, 17.0, 3.8, 3.2, Color("#171022"))
			_ellipse_px(img, 18.0, 17.0, 1.8, 1.5, Color("#FFBE3B"))
			_ellipse_px(img, 34.0, 17.0, 1.8, 1.5, Color("#FFBE3B"))
			_px(img, 18, 17, Color("#FFF6C4"))
			_px(img, 34, 17, Color("#FFF6C4"))
			# Nasal cavity
			_ellipse_px(img, 26.0, 23.0, 2.2, 2.0, Color("#171022"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		"floating_time_shard":
			# Bobbing amber-violet floating time shard (4 stepped frames)
			for f in range(4):
				var img := Image.create(18, 32, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				var bob := -2 if (f == 1 or f == 2) else 0
				# Ground shadow halo
				_ellipse_px(img, 9.0, 27.0, 5.0, 2.0, Color("#120A1E", 0.65))
				# Diamond crystal shard
				for y in range(6, 22):
					var dist_mid := absi(y - 14)
					var hw := maxi(0, 5 - int(floorf(float(dist_mid) * 0.65)))
					for x in range(9 - hw, 9 + hw + 1):
						var c := Color("#9D4EDD") if x > 9 else Color("#FFBE3B")
						if dist_mid <= 2 and x == 9:
							c = Color("#FFF6C4")
						_px(img, x, y + bob, c)
				_outline_image(img, dark)
				frames.append(ImageTexture.create_from_image(img))

		"accord_obelisk":
			# Carved Accord stone obelisk with pulsing #63E2FF sigil (2 frames)
			for f in range(2):
				var img := Image.create(20, 42, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_rect_px(img, 4, 34, 12, 5, Color("#5A4A3A"))
				_rect_px(img, 6, 8, 8, 27, Color("#2C263B"))
				_rect_px(img, 6, 8, 3, 27, Color("#483F5E"))
				# Bronze cap pyramid
				for y in range(3, 9):
					var hw := clampi(y - 2, 1, 4)
					_rect_px(img, 10 - hw, y, hw * 2, 1, Color("#C49354"))
				# Etched Accord glyph down front
				var sig_c := Color("#63E2FF") if f == 0 else Color("#FFBE3B")
				for sy in [12, 13, 16, 17, 18, 22, 23, 27, 28]:
					_px(img, 10, sy, sig_c)
				_px(img, 9, 17, Color("#FFF6C4"))
				_px(img, 11, 17, Color("#FFF6C4"))
				_outline_image(img, dark)
				frames.append(ImageTexture.create_from_image(img))

		"chrono_rift_pad":
			# Ground-flush Chrono-Rift anchor pad (4 stepped swirling frames)
			for f in range(4):
				var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_ellipse_px(img, 16.0, 12.0, 14.0, 9.5, Color("#2A203A"))
				_ellipse_px(img, 16.0, 12.0, 12.0, 8.0, Color("#8C6239"))
				_ellipse_px(img, 16.0, 12.0, 10.0, 6.5, Color("#1A102B"))
				var ring_c := Color("#9D4EDD") if (f % 2 == 0) else Color("#63E2FF")
				_ellipse_px(img, 16.0, 12.0, 7.5, 4.8, ring_c)
				_ellipse_px(img, 16.0, 12.0, 4.5, 2.8, Color("#1A102B"))
				_ellipse_px(img, 16.0, 12.0, 2.2, 1.4, Color("#FFF6C4"))
				# Rotating cardinal rune pips
				var ang := float(f) * (PI * 0.5)
				for k in range(4):
					var a := ang + float(k) * (PI * 0.5)
					_px(img, int(roundf(16.0 + cos(a) * 9.0)), int(roundf(12.0 + sin(a) * 6.0)), Color("#FFBE3B"))
				_outline_image(img, dark)
				frames.append(ImageTexture.create_from_image(img))

		"junction_signpost":
			var img := Image.create(16, 22, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 7, 11, 2, 9, Color("#6E4826"))
			_rect_px(img, 2, 4, 12, 8, Color("#8C5D32"))
			_rect_px(img, 3, 5, 10, 6, Color("#C49354"))
			_rect_px(img, 4, 6, 8, 1, Color("#4D3018"))
			_rect_px(img, 4, 8, 6, 1, Color("#4D3018"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

		_:
			var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_ellipse_px(img, 8.0, 8.0, 6.0, 6.0, Color("#FFBE3B"))
			_outline_image(img, dark)
			frames.append(ImageTexture.create_from_image(img))

	_tex_frames_cache[kind] = frames
	return frames


class _AnimatedLandmarkProp extends Node2D:
	var frames: Array[ImageTexture] = []
	var frame_duration: float = 0.35
	var _sprite: Sprite2D = null
	var _accum: float = 0.0
	var _idx: int = 0

	func setup(p_frames: Array[ImageTexture], p_frame_dur: float = 0.35, foot_offset_y: float = 0.0, add_collider: bool = false, col_size: Vector2 = Vector2(16, 10)) -> void:
		frames = p_frames
		frame_duration = maxf(0.10, p_frame_dur)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not frames.is_empty():
			_sprite.texture = frames[0]
			_sprite.offset = Vector2(0.0, roundf(-frames[0].get_size().y * 0.5 + foot_offset_y))
		add_child(_sprite)
		if add_collider:
			var sb := StaticBody2D.new()
			sb.collision_layer = 2
			sb.collision_mask = 0
			var cs := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = col_size.round()
			cs.shape = rect
			cs.position = Vector2(0.0, -roundf(col_size.y * 0.25))
			sb.add_child(cs)
			add_child(sb)

	func _process(delta: float) -> void:
		if frames.size() <= 1 or not is_instance_valid(_sprite):
			return
		_accum += delta
		if _accum >= frame_duration:
			_accum = fmod(_accum, frame_duration)
			_idx = (_idx + 1) % frames.size()
			_sprite.texture = frames[_idx]


static func spawn_landmark(
	parent: Node2D,
	kind: String,
	world_pos: Vector2,
	add_collider: bool = true,
	col_size: Vector2 = Vector2(18.0, 10.0),
	foot_offset_y: float = 2.0,
	z_override: int = 0
) -> Node2D:
	var frames := get_landmark_frames(kind)
	var prop := _AnimatedLandmarkProp.new()
	prop.name = "Landmark_%s_%d_%d" % [kind, int(roundf(world_pos.x)), int(roundf(world_pos.y))]
	prop.position = world_pos.round()
	prop.z_index = z_override
	prop.setup(frames, 0.35, foot_offset_y, add_collider, col_size)
	parent.add_child(prop)
	return prop


static func decorate_zone_for_habitat(zone: OverworldZone2D, canonical_habitat: String) -> int:
	## Places habitat-signature Y-sorted focal landmarks, animated props, and junction signposts
	## cleanly around existing buildings, roads, spawns, and warps (strict integer coordinates).
	if zone == null or not is_instance_valid(zone.ysort_entities):
		return 0
	var spawned: int = 0
	var map_px := zone.get_map_pixel_size()
	var cx := roundf(map_px.x * 0.5)
	var cy := roundf(map_px.y * 0.5)
	var ex_rects := zone.get_building_exclusion_rects(14.0)

	var can_place := func(pos: Vector2, allow_road: bool = false, min_clearance: float = 26.0) -> bool:
		var p := pos.round()
		if p.x < 40.0 or p.y < 40.0 or p.x > map_px.x - 40.0 or p.y > map_px.y - 40.0:
			return false
		var tc := Vector2i(int(p.x / float(OverworldZone2D.TILE_SIZE)), int(p.y / float(OverworldZone2D.TILE_SIZE)))
		if is_instance_valid(zone.ground_layer):
			var ac := zone.ground_layer.get_cell_atlas_coords(tc)
			if ac == OverworldZone2D.ATLAS_TILE_CLIFF or ac == OverworldZone2D.ATLAS_TILE_WATER:
				return false
		if not allow_road and is_instance_valid(zone.detail_layer):
			if zone.detail_layer.get_cell_source_id(tc) != -1:
				return false
		for br in ex_rects:
			if br.has_point(p):
				return false
		for ch in zone.ysort_entities.get_children():
			if ch is Node2D and (ch as Node2D).position.distance_to(p) < min_clearance:
				return false
		if is_instance_valid(zone.spawns_root):
			for sp in zone.spawns_root.get_children():
				if sp is Node2D and (sp as Node2D).position.distance_to(p) < 34.0:
					return false
		if is_instance_valid(zone.warps_root):
			for wp in zone.warps_root.get_children():
				if wp is Node2D and (wp as Node2D).position.distance_to(p) < 42.0:
					return false
		return true

	var try_place := func(kind: String, preferred: Vector2, solid: bool, col_sz: Vector2, allow_road: bool = false, z_ord: int = 0) -> bool:
		# Try exact preferred spot first, then small integer ring offsets so focal landmarks always land cleanly!
		var offsets: Array[Vector2] = [
			Vector2.ZERO, Vector2(24, 0), Vector2(-24, 0), Vector2(0, 24), Vector2(0, -24),
			Vector2(36, 20), Vector2(-36, 20), Vector2(36, -20), Vector2(-36, -20),
			Vector2(56, 0), Vector2(-56, 0), Vector2(0, 48), Vector2(0, -48),
		]
		for off in offsets:
			var cand := (preferred + off).round()
			if can_place.call(cand, allow_road, 24.0 if solid else 16.0):
				var target_parent: Node2D = zone.ysort_entities if z_ord == 0 else zone
				spawn_landmark(target_parent, kind, cand, solid, col_sz, 2.0, z_ord)
				return true
		return false

	match canonical_habitat:
		"triassic_basin":
			# Spinning wind-wheel clearly visible in sunlit NE meadow (never behind top-left HUD banner!), amber-veined boulders, fern thickets, rope-bridge rails
			if try_place.call("ginkgo_wind_wheel", Vector2(cx + 82.0, cy - 48.0), true, Vector2(14, 10)): spawned += 1
			for p in [Vector2(cx - 88.0, cy + 52.0), Vector2(cx + 104.0, cy + 48.0), Vector2(cx + 132.0, cy - 16.0)]:
				if try_place.call("amber_boulder", p, true, Vector2(18, 12)): spawned += 1
			for p in [Vector2(cx - 144.0, cy - 20.0), Vector2(cx + 140.0, cy - 12.0), Vector2(cx - 64.0, cy + 88.0), Vector2(cx + 68.0, cy + 82.0)]:
				if try_place.call("fern_thicket", p, false, Vector2.ZERO): spawned += 1
			for p in [Vector2(cx - 48.0, cy + 36.0), Vector2(cx + 48.0, cy + 36.0)]:
				if try_place.call("rope_bridge_post", p, true, Vector2(20, 8)): spawned += 1

		"volcanic_caldera":
			# Glowing magma vents, tall obsidian monoliths, carved bronze Warden braziers
			for p in [Vector2(cx - 56.0, cy - 44.0), Vector2(cx + 56.0, cy - 44.0), Vector2(cx - 60.0, cy + 56.0), Vector2(cx + 60.0, cy + 56.0)]:
				if try_place.call("warden_brazier", p, true, Vector2(12, 10)): spawned += 1
			for p in [Vector2(cx - 108.0, cy - 12.0), Vector2(cx + 108.0, cy - 12.0), Vector2(cx - 116.0, cy + 72.0), Vector2(cx + 116.0, cy + 72.0)]:
				if try_place.call("magma_vent", p, true, Vector2(18, 12)): spawned += 1
			for p in [Vector2(cx - 148.0, cy - 72.0), Vector2(cx + 148.0, cy - 72.0), Vector2(cx - 148.0, cy + 96.0), Vector2(cx + 148.0, cy + 96.0)]:
				if try_place.call("obsidian_monolith", p, true, Vector2(14, 12)): spawned += 1

		"amber_canopy":
			# Giant resin-dripping cycad trunks + glowing sap lanterns marking boardwalk paths
			for p in [Vector2(cx - 96.0, cy - 48.0), Vector2(cx + 96.0, cy - 48.0), Vector2(cx - 112.0, cy + 68.0), Vector2(cx + 112.0, cy + 68.0)]:
				if try_place.call("resin_cycad_trunk", p, true, Vector2(16, 12)): spawned += 1
			for p in [Vector2(cx - 52.0, cy - 28.0), Vector2(cx + 52.0, cy - 28.0), Vector2(cx - 52.0, cy + 44.0), Vector2(cx + 52.0, cy + 44.0)]:
				if try_place.call("sap_lantern_post", p, true, Vector2(10, 8)): spawned += 1

		"coastal_lagoon":
			# Sun-bleached ribcage arches framing avenues + sandstone tidepool rocks
			for p in [Vector2(cx, cy - 64.0), Vector2(cx, cy + 74.0)]:
				if try_place.call("ribcage_arch", p, false, Vector2.ZERO, true): spawned += 1
			for p in [Vector2(cx - 96.0, cy - 20.0), Vector2(cx + 96.0, cy - 20.0), Vector2(cx - 104.0, cy + 56.0), Vector2(cx + 104.0, cy + 56.0)]:
				if try_place.call("tidepool_rock", p, true, Vector2(20, 12)): spawned += 1

		"obsidian_badlands":
			# Storm-glass lightning rods crackling with static + jagged dark-glass spires + trading banners
			for p in [Vector2(cx - 72.0, cy - 44.0), Vector2(cx + 72.0, cy - 44.0), Vector2(cx - 72.0, cy + 56.0), Vector2(cx + 72.0, cy + 56.0)]:
				if try_place.call("storm_lightning_rod", p, true, Vector2(14, 10)): spawned += 1
			for p in [Vector2(cx - 128.0, cy - 16.0), Vector2(cx + 128.0, cy - 16.0), Vector2(cx - 124.0, cy + 84.0), Vector2(cx + 124.0, cy + 84.0)]:
				if try_place.call("dark_glass_spire", p, true, Vector2(16, 12)): spawned += 1
			for p in [Vector2(cx - 44.0, cy - 18.0), Vector2(cx + 44.0, cy - 18.0)]:
				if try_place.call("trading_banner", p, true, Vector2(10, 8)): spawned += 1

		"glacial_ridge":
			# Ice-crystal pillars, steaming geothermal hot-spring pockets, timber hearth-shelter
			if try_place.call("hearth_shelter", Vector2(cx - 112.0, cy + 48.0), true, Vector2(36, 18)): spawned += 1
			for p in [Vector2(cx + 96.0, cy - 24.0), Vector2(cx - 96.0, cy - 36.0)]:
				if try_place.call("geothermal_spring", p, true, Vector2(26, 14)): spawned += 1
			for p in [Vector2(cx - 60.0, cy - 52.0), Vector2(cx + 60.0, cy - 52.0), Vector2(cx - 64.0, cy + 68.0), Vector2(cx + 64.0, cy + 68.0)]:
				if try_place.call("ice_crystal_pillar", p, true, Vector2(14, 10)): spawned += 1

		"sunken_reef":
			# Ancient coral terraces, bioluminescent kelp arches, cascading waterfall backdrops, cliffside watchtower
			if try_place.call("reef_watchtower", Vector2(cx + 118.0, cy - 58.0), true, Vector2(22, 16)): spawned += 1
			for p in [Vector2(cx - 88.0, 54.0), Vector2(cx + 88.0, 54.0)]:
				spawn_landmark(zone, "waterfall_backdrop", p.round(), false, Vector2.ZERO, 0.0, -4)
				spawned += 1
			for p in [Vector2(cx, cy - 56.0), Vector2(cx, cy + 68.0)]:
				if try_place.call("kelp_arch", p, false, Vector2.ZERO, true): spawned += 1
			for p in [Vector2(cx - 92.0, cy + 16.0), Vector2(cx + 92.0, cy + 16.0), Vector2(cx - 80.0, cy + 72.0)]:
				if try_place.call("coral_terrace", p, true, Vector2(22, 12)): spawned += 1

		"chrono_ossuary":
			# Colossal fossilized titan skulls framed clearly in view, floating amber-violet time shards, carved Accord stone obelisks, Chrono-Rift anchor pad
			for p in [Vector2(cx - 106.0, cy + 66.0), Vector2(cx + 106.0, cy + 66.0)]:
				if try_place.call("titan_skull", p, true, Vector2(36, 18)): spawned += 1
			for p in [Vector2(cx - 62.0, cy + 16.0), Vector2(cx + 62.0, cy + 16.0), Vector2(cx - 68.0, cy + 88.0), Vector2(cx + 68.0, cy + 88.0)]:
				if try_place.call("accord_obelisk", p, true, Vector2(14, 10)): spawned += 1
			for p in [Vector2(cx - 94.0, cy + 36.0), Vector2(cx + 94.0, cy + 36.0), Vector2(cx - 34.0, cy - 12.0), Vector2(cx + 34.0, cy - 12.0)]:
				if try_place.call("floating_time_shard", p, false, Vector2.ZERO): spawned += 1
			# Flush ground Chrono-Rift Anchor Pad unobstructed inside the central plaza!
			spawn_landmark(zone, "chrono_rift_pad", Vector2(cx, cy + 36.0).round(), false, Vector2.ZERO, 0.0, -3)
			spawned += 1

	# Universal Navigation Readability: junction signpost near central intersection
	if try_place.call("junction_signpost", Vector2(cx + 34.0, cy + 28.0), true, Vector2(10, 8)):
		spawned += 1

	return spawned
