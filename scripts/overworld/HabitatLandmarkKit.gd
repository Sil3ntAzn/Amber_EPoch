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


static func get_zone_banner_subtitle(zone_id: String, canonical_habitat: String) -> String:
	## Authentic per-settlement subtitle on the top-left Zone Banner while preserving
	## canonical habitat subtitles for Basalt Haven (TRIASSIC BASIN) & Bogstilt (AMBER CANOPY).
	match zone_id.strip_edges().to_lower():
		"ochrebasin", "ochre_basin":
			return "TRIASSIC CANYON QUARRY"
		"sparkcrag_city", "sparkcrag":
			return "STORM-GLASS METROPOLIS"
		"amberlink_hub":
			return "SKYRAIL METROPOLIS"
		"tideglass_cove":
			return "COASTAL HARBOR CITY"
		"drakeperch":
			return "CRETACEOUS DRAGON CITADEL"
		"drakeperch_summit", "kpg_central_spire":
			return "DRAGON PINNACLE SUMMIT"
		"rimwatch_camp":
			return "CALDERA RIM BASECAMP"
		"geyserwind_hall":
			return "THE WORLDHEARTH SUMMIT"
		_:
			return get_habitat_subtitle(canonical_habitat)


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
	# Biome-tinted dark outlines (eliminates harsh #000000 / #110E14 sticker edges!)
	var out_forest := Color("#1A3B22")
	var out_wood := Color("#2F2116")
	var out_stone_warm := Color("#2B261E")
	var out_volcanic := Color("#241718")
	var out_coastal := Color("#3D3122")
	var out_storm := Color("#192033")
	var out_glacial := Color("#2D4C68")
	var out_reef := Color("#163642")
	var out_ossuary := Color("#1B162C")
	var out_moss_wood := Color("#24361F")

	match kind:
		"ginkgo_wind_wheel":
			# Spinning timber-and-copper wind-wheel (4 stepped frames)
			for f in range(4):
				var img := Image.create(28, 36, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				# Timber mast + mossy stone base
				_rect_px(img, 10, 29, 8, 5, Color("#655E52"))
				_rect_px(img, 11, 28, 6, 2, Color("#8D8576"))
				_px(img, 10, 32, Color("#3A6B38"))
				_px(img, 17, 33, Color("#3A6B38"))
				_rect_px(img, 12, 13, 4, 16, Color("#7A4F2B"))
				_rect_px(img, 13, 13, 2, 16, Color("#A46E3C"))
				# 4 rotating copper-and-canvas sails
				var base_ang := float(f) * (PI * 0.25)
				for b in range(4):
					var ang := base_ang + float(b) * (PI * 0.5)
					for r in range(2, 11):
						var sx := int(roundf(14.0 + cos(ang) * float(r)))
						var sy := int(roundf(12.0 + sin(ang) * float(r)))
						_px(img, sx, sy, Color("#D89F48") if r < 5 else Color("#EFE2C2"))
						var px2 := int(roundf(14.0 + cos(ang + 0.18) * float(r)))
						var py2 := int(roundf(12.0 + sin(ang + 0.18) * float(r)))
						if r >= 4:
							_px(img, px2, py2, Color("#CBB68A"))
				_ellipse_px(img, 14.0, 12.0, 2.5, 2.5, Color("#E6A832"))
				_px(img, 14, 12, Color("#FFF4C2"))
				_outline_image(img, out_wood)
				frames.append(ImageTexture.create_from_image(img))

		"amber_boulder":
			var img := Image.create(24, 20, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_ellipse_px(img, 12.0, 12.5, 9.5, 5.8, Color("#494642"))
			_ellipse_px(img, 11.0, 10.5, 7.6, 4.4, Color("#68635B"))
			_ellipse_px(img, 9.5, 8.8, 4.2, 2.1, Color("#8C867A"))
			# Subtle moss patch clinging to boulder base
			for mp in [Vector2i(5, 14), Vector2i(6, 15), Vector2i(7, 15), Vector2i(17, 14), Vector2i(18, 13)]:
				_px(img, mp.x, mp.y, Color("#3B6E36"))
			# Glowing amber vein crack (#FFBE3B / #FFF6C4)
			for p in [Vector2i(7, 12), Vector2i(8, 11), Vector2i(9, 11), Vector2i(10, 10), Vector2i(11, 11), Vector2i(12, 12), Vector2i(13, 12), Vector2i(14, 11), Vector2i(15, 10), Vector2i(16, 10)]:
				_px(img, p.x, p.y, Color("#E8A428"))
			for p in [Vector2i(10, 10), Vector2i(13, 12), Vector2i(15, 10)]:
				_px(img, p.x, p.y, Color("#FFF3B8"))
			_outline_image(img, out_stone_warm)
			frames.append(ImageTexture.create_from_image(img))

		"fern_thicket":
			# Layered prehistoric fern tuft with feathered fronds (deep forest green outline!)
			var img := Image.create(28, 22, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			# Shaded base mound
			_ellipse_px(img, 14.0, 16.0, 10.5, 4.0, Color("#1E4C25"))
			# Radiating prehistoric cycad/fern fronds
			var frond_specs := [
				Vector3(-8.5, -2.5, 0.0), Vector3(-5.5, -6.5, 1.0), Vector3(0.0, -8.5, 2.0),
				Vector3(5.5, -6.5, 1.0), Vector3(8.5, -2.5, 0.0),
				Vector3(-3.5, -3.5, 1.0), Vector3(3.5, -3.5, 1.0),
			]
			for fs in frond_specs:
				var tip := Vector2(14.0 + fs.x, 15.0 + fs.y)
				var base := Vector2(14.0, 16.0)
				for s in range(9):
					var t := float(s) / 8.0
					var pt := base.lerp(tip, t)
					var w_r := 2.4 * (1.0 - t * 0.55)
					var col := Color("#26632E") if t < 0.35 else (Color("#428E3B") if t < 0.72 else Color("#78C454"))
					_ellipse_px(img, pt.x, pt.y, w_r, maxf(1.2, w_r * 0.75), col)
				_px(img, int(roundf(tip.x)), int(roundf(tip.y)), Color("#A8E672"))
			_outline_image(img, out_forest)
			frames.append(ImageTexture.create_from_image(img))

		"cycad_frond_cluster":
			# Tall layered Triassic cycad palm & broad radiating fern fronds for Fernhollow clearings
			var img := Image.create(32, 28, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			# Short ringed prehistoric cycad trunk base
			_rect_px(img, 13, 17, 6, 8, Color("#5A4128"))
			_rect_px(img, 14, 18, 4, 1, Color("#7D5B39"))
			_rect_px(img, 14, 21, 4, 1, Color("#7D5B39"))
			_rect_px(img, 14, 24, 4, 1, Color("#3E2B1A"))
			# Broad 7-frond arching prehistoric crown
			var crown_origin := Vector2(16.0, 16.0)
			var arch_tips := [
				Vector2(4.0, 15.0), Vector2(6.0, 8.0), Vector2(11.0, 4.0),
				Vector2(16.0, 3.0),
				Vector2(21.0, 4.0), Vector2(26.0, 8.0), Vector2(28.0, 15.0),
			]
			for tip in arch_tips:
				for s in range(11):
					var t := float(s) / 10.0
					var arch_y := -sin(t * PI) * 3.2
					var pt := crown_origin.lerp(tip, t) + Vector2(0.0, arch_y)
					var rad := 2.3 * (1.0 - t * 0.55)
					var col := Color("#1E5226") if t < 0.30 else (Color("#378236") if t < 0.68 else Color("#6BBC4E"))
					_ellipse_px(img, pt.x, pt.y, rad, maxf(1.0, rad * 0.72), col)
				_px(img, int(roundf(tip.x)), int(roundf(tip.y)), Color("#A6E36E"))
			# Central sunlit rosette heart
			_ellipse_px(img, 16.0, 15.0, 3.0, 2.0, Color("#4E9E44"))
			_px(img, 16, 14, Color("#C6F08A"))
			_outline_image(img, out_forest)
			frames.append(ImageTexture.create_from_image(img))

		"rope_bridge_post":
			var img := Image.create(24, 18, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 3, 5, 3, 11, Color("#6E4826"))
			_rect_px(img, 18, 5, 3, 11, Color("#6E4826"))
			_rect_px(img, 4, 5, 1, 10, Color("#A87342"))
			_rect_px(img, 19, 5, 1, 10, Color("#A87342"))
			for x in range(6, 18):
				var sag := 1 if (x >= 9 and x <= 14) else 0
				_px(img, x, 8 + sag, Color("#D4B072"))
				_px(img, x, 12 + sag, Color("#B58E50"))
			_outline_image(img, out_wood)
			frames.append(ImageTexture.create_from_image(img))

		"magma_vent":
			# Deeply recessed volcanic magma vent with charred rock lip & 4-frame pulsing heat
			for f in range(4):
				var img := Image.create(26, 22, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				# Jagged basalt outer crater rim
				_ellipse_px(img, 13.0, 14.0, 10.5, 5.5, Color("#2C2023"))
				_ellipse_px(img, 13.0, 13.0, 8.8, 4.4, Color("#4A383C"))
				_ellipse_px(img, 12.0, 11.8, 7.6, 3.2, Color("#634C4E"))
				# Recessed shadow wall inside crater
				_ellipse_px(img, 13.0, 13.2, 6.2, 3.0, Color("#1D1214"))
				var glow_r := 4.8 if (f % 2 == 0) else 5.4
				_ellipse_px(img, 13.0, 13.5, glow_r, glow_r * 0.50, Color("#C9340A"))
				_ellipse_px(img, 13.0, 13.5, glow_r * 0.72, glow_r * 0.36, Color("#FF6A14"))
				_ellipse_px(img, 13.0, 13.5, glow_r * 0.44, glow_r * 0.22, Color("#FFE28A"))
				# Subtle rising pixel ember sparks
				var sy := 7 - (f % 3)
				_px(img, 11 + (f % 2), sy, Color("#FF7B00", 0.85))
				_px(img, 15 - (f % 2), sy + 2, Color("#FFD166", 0.80))
				_outline_image(img, out_volcanic)
				frames.append(ImageTexture.create_from_image(img))

		"obsidian_monolith":
			var img := Image.create(20, 38, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			for y in range(4, 35):
				var half_w := clampi(int(roundf(1.0 + float(y - 4) * 0.24)), 1, 7)
				for x in range(10 - half_w, 10 + half_w + 1):
					var col := Color("#231C28") if x > 10 else Color("#3A2F42")
					if x == 10 - half_w:
						col = Color("#61506E")
					elif y > 29:
						col = col.darkened(0.18)
					_px(img, x, y, col)
			# Glowing volcanic amber runes etched down center
			for ry in [11, 12, 15, 16, 17, 21, 22, 26, 27]:
				_px(img, 10, ry, Color("#FF7B00"))
			for ry2 in [12, 16, 22]:
				_px(img, 9, ry2, Color("#FFD166"))
			_outline_image(img, out_volcanic)
			frames.append(ImageTexture.create_from_image(img))

		"warden_brazier":
			# Carved basalt-and-bronze Warden brazier with layered flickering flame & warm rim highlight
			for f in range(4):
				var img := Image.create(20, 30, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				# Stepped volcanic basalt base
				_rect_px(img, 5, 24, 10, 4, Color("#3A3136"))
				_rect_px(img, 6, 23, 8, 2, Color("#5A4C52"))
				# Forged bronze fluted stem & fire cup
				_rect_px(img, 8, 15, 4, 9, Color("#7C532E"))
				_rect_px(img, 9, 15, 2, 9, Color("#BD8B4E"))
				_rect_px(img, 4, 12, 12, 4, Color("#734D2A"))
				_rect_px(img, 5, 12, 10, 2, Color("#DFA85C"))
				_rect_px(img, 6, 11, 8, 2, Color("#3A1A10"))
				# Layered dancing flame tongue + stray ember spark
				var sw := -1 if (f == 1) else (1 if (f == 3) else 0)
				_ellipse_px(img, 10.0, 9.5, 4.2, 3.2, Color("#E6420A"))
				_ellipse_px(img, 10.0 + float(sw) * 0.6, 7.8, 2.8, 2.8, Color("#FF9E22"))
				_ellipse_px(img, 10.0 + float(sw), 6.5, 1.5, 2.0, Color("#FFE28A"))
				_px(img, 10 + sw, 4, Color("#FFF8D4"))
				_px(img, 10 - sw, 2 + (f % 2), Color("#FF9428", 0.85))
				_outline_image(img, out_volcanic)
				frames.append(ImageTexture.create_from_image(img))

		"resin_cycad_trunk":
			# Giant ringed prehistoric cycad trunk with radiating frond crown dripping #FFE14D amber resin (4 frames)
			for f in range(4):
				var img := Image.create(30, 40, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_rect_px(img, 11, 17, 8, 20, Color("#563B22"))
				for y in range(19, 36, 3):
					_rect_px(img, 11, y, 8, 1, Color("#7A5634"))
				# Radiating layered prehistoric cycad fronds (replaces smooth pill dome!)
				var c_org := Vector2(15.0, 15.0)
				for tip: Vector2 in [
					Vector2(3.0, 14.0), Vector2(5.0, 8.0), Vector2(10.0, 4.0),
					Vector2(15.0, 3.0), Vector2(20.0, 4.0), Vector2(25.0, 8.0), Vector2(27.0, 14.0),
				]:
					for s in range(10):
						var t := float(s) / 9.0
						var pt := c_org.lerp(tip, t) + Vector2(0.0, -sin(t * PI) * 2.4)
						var r_f := 2.2 * (1.0 - t * 0.5)
						var fc := Color("#1D5627") if t < 0.35 else (Color("#348438") if t < 0.72 else Color("#6DC050"))
						_ellipse_px(img, pt.x, pt.y, r_f, maxf(1.0, r_f * 0.75), fc)
				# Glowing resin streak + falling droplet
				_rect_px(img, 13, 19, 2, 6, Color("#FFE14D"))
				_px(img, 13, 20, Color("#FFF6C4"))
				var drop_y := 26 + f * 3
				_rect_px(img, 13, drop_y, 2, 2, Color("#FFE14D"))
				_px(img, 13, drop_y, Color("#FFF6C4"))
				_outline_image(img, out_forest)
				frames.append(ImageTexture.create_from_image(img))

		"sap_lantern_post":
			# Moss-wrapped wooden stilt lantern post with glowing warm amber sap lamp
			var img := Image.create(18, 32, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 6, 10, 4, 20, Color("#5E4326"))
			_rect_px(img, 7, 10, 2, 19, Color("#8F673B"))
			# Soft moss creeping up base of stilt post
			_rect_px(img, 6, 25, 4, 4, Color("#2E5C2C"))
			_px(img, 7, 24, Color("#5AA348"))
			_px(img, 9, 26, Color("#5AA348"))
			_rect_px(img, 6, 7, 8, 2, Color("#7A552E"))
			# Glowing warm amber sap lantern hanging at right
			_rect_px(img, 11, 9, 4, 6, Color("#FFCA3A"))
			_rect_px(img, 12, 10, 2, 4, Color("#FFF7CC"))
			_rect_px(img, 11, 9, 4, 1, Color("#5C4022"))
			_rect_px(img, 11, 15, 4, 1, Color("#5C4022"))
			_outline_image(img, out_moss_wood)
			frames.append(ImageTexture.create_from_image(img))

		"marsh_reed_cluster":
			# Swaying prehistoric marsh cattails & mossy ferns with soft moss-green outline
			for f in range(4):
				var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				var sw := -1 if (f == 1) else (1 if (f == 3) else 0)
				_ellipse_px(img, 12.0, 18.0, 8.5, 3.2, Color("#234E27"))
				for rx in [6, 10, 14, 18]:
					var h_top := 6 if (rx == 10 or rx == 14) else 9
					for y in range(h_top, 19):
						var lean := sw if y < 12 else 0
						_px(img, rx + lean, y, Color("#3B7A36") if y > 11 else Color("#66B44A"))
					# Cattail tip on two stalks
					if rx == 10 or rx == 18:
						_rect_px(img, rx + sw - 1, h_top, 2, 4, Color("#6E4626"))
						_px(img, rx + sw - 1, h_top, Color("#96643C"))
				_outline_image(img, out_forest)
				frames.append(ImageTexture.create_from_image(img))

		"ribcage_arch":
			# Sun-bleached prehistoric ribcage arch framing Coastal Lagoon beachline
			var img := Image.create(54, 34, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			var bone_d := Color("#B8A586")
			var bone_m := Color("#DFD1B5")
			var bone_h := Color("#F7EED8")
			for rib_off in [-6, 0, 6]:
				for t_i in range(28):
					var ang := PI + (float(t_i) / 27.0) * PI
					var rx := 27.0 + cos(ang) * (20.0 + float(rib_off) * 0.45)
					var ry := 29.0 + sin(ang) * (22.0 + float(rib_off) * 0.25)
					_ellipse_px(img, rx, ry, 2.2, 2.0, bone_m if rib_off == 0 else bone_d)
					if sin(ang) < -0.45:
						_px(img, int(roundf(rx)), int(roundf(ry)) - 1, bone_h)
			_outline_image(img, out_coastal)
			frames.append(ImageTexture.create_from_image(img))

		"tidepool_rock":
			var img := Image.create(28, 20, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_ellipse_px(img, 14.0, 11.0, 12.0, 6.5, Color("#B59663"))
			_ellipse_px(img, 14.0, 10.5, 9.0, 4.5, Color("#D8BE8C"))
			_ellipse_px(img, 14.0, 11.0, 6.5, 3.0, Color("#2EC4D6"))
			_ellipse_px(img, 12.5, 10.0, 2.5, 1.0, Color("#C6FBFF"))
			_outline_image(img, out_coastal)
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
			_outline_image(img, out_storm)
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
				_outline_image(img, out_storm)
				frames.append(ImageTexture.create_from_image(img))

		"trading_banner":
			var img := Image.create(16, 30, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 7, 4, 2, 24, Color("#8C6239"))
			_rect_px(img, 4, 6, 8, 2, Color("#C49354"))
			_rect_px(img, 5, 8, 6, 12, Color("#8A2432"))
			_rect_px(img, 6, 9, 4, 9, Color("#C43648"))
			_rect_px(img, 7, 11, 2, 4, Color("#FFBE3B"))
			_outline_image(img, out_wood)
			frames.append(ImageTexture.create_from_image(img))

		"ice_crystal_pillar":
			# Multi-faceted glacial ice crystal spire cluster with crisp diagonal facet seams & blue-slate outline
			var img := Image.create(24, 38, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			# Main central faceted crystal spire
			for y in range(4, 35):
				var hw := clampi(int(roundf(1.0 + float(y - 4) * 0.20)), 1, 6)
				for x in range(12 - hw, 12 + hw + 1):
					var col := Color("#4B9EC6") if x > 12 else Color("#8EDAF2")
					if x == 12 - hw + 1 or ((x + y) % 9 == 0 and x <= 12):
						col = Color("#E8FBFF")
					elif y > 29:
						col = Color("#3F86AE")
					_px(img, x, y, col)
			# Flanking smaller angled crystal shards
			for y2 in range(17, 35):
				var hw2 := clampi(int(roundf(1.0 + float(y2 - 17) * 0.18)), 1, 3)
				for x2 in range(6 - hw2, 6 + hw2 + 1):
					_px(img, x2, y2, Color("#A8ECFA") if x2 <= 6 else Color("#5AAED4"))
			for y3 in range(21, 35):
				var hw3 := clampi(int(roundf(1.0 + float(y3 - 21) * 0.18)), 1, 3)
				for x3 in range(18 - hw3, 18 + hw3 + 1):
					_px(img, x3, y3, Color("#78CCE8") if x3 <= 18 else Color("#408CB4"))
			_outline_image(img, out_glacial)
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
				_outline_image(img, out_glacial)
				frames.append(ImageTexture.create_from_image(img))

		"hearth_shelter":
			# Snow-capped timber hearth shelter with soft blue-slate outline & glowing warm fire pit
			var img := Image.create(44, 34, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 8, 16, 4, 15, Color("#6E4826"))
			_rect_px(img, 32, 16, 4, 15, Color("#6E4826"))
			_rect_px(img, 12, 17, 20, 13, Color("#342A30"))
			# Snow-capped pitched timber roof with soft blue-slate snow shading
			for y in range(5, 17):
				var inset := maxi(0, (15 - y))
				var col := Color("#EDF8FF") if y < 10 else (Color("#B4D6EB") if y < 13 else Color("#8C5D32"))
				_rect_px(img, 4 + inset, y, 36 - inset * 2, 1, col)
			# Warm glowing hearth ember inside
			_ellipse_px(img, 22.0, 26.0, 5.0, 2.8, Color("#F26812"))
			_ellipse_px(img, 22.0, 25.0, 2.8, 1.8, Color("#FFE28A"))
			_px(img, 22, 24, Color("#FFF9DB"))
			_outline_image(img, out_glacial)
			frames.append(ImageTexture.create_from_image(img))

		"snowy_pine_cluster":
			# Snow-laden alpine prehistoric pine with soft blue-slate outline (#2D4C68)
			var img := Image.create(28, 36, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 12, 26, 4, 7, Color("#5A4234"))
			_rect_px(img, 13, 26, 2, 7, Color("#7A5C48"))
			# 3 tiered frosted evergreen boughs topped with crisp blue-shaded snowdrifts
			var tiers := [Vector3(24.0, 10.5, 4.0), Vector3(17.5, 8.5, 4.0), Vector3(11.0, 6.2, 3.8)]
			for t in tiers:
				_ellipse_px(img, 14.0, t.x, t.y, t.z, Color("#2E5C63"))
				_ellipse_px(img, 14.0, t.x - 1.2, t.y * 0.88, t.z * 0.72, Color("#9EC8E0"))
				_ellipse_px(img, 14.0, t.x - 2.2, t.y * 0.72, t.z * 0.50, Color("#EAF7FF"))
			_ellipse_px(img, 14.0, 6.0, 2.4, 2.6, Color("#EAF7FF"))
			_outline_image(img, out_glacial)
			frames.append(ImageTexture.create_from_image(img))

		"coral_terrace":
			# Weathered sea-cliff basalt outcrop & branching reef coral (rich muted coastal palette!)
			var img := Image.create(30, 24, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			# Sculpted dark sea-basalt base shelf
			_ellipse_px(img, 15.0, 17.5, 11.5, 4.2, Color("#243E4A"))
			_ellipse_px(img, 14.5, 16.0, 9.5, 3.2, Color("#3A5D69"))
			# Branching muted crimson-rose & ochre-teal reef coral prongs
			for br in [Vector3(9.0, 13.0, 1.0), Vector3(11.0, 9.5, 1.0), Vector3(7.0, 10.5, 1.0)]:
				_ellipse_px(img, br.x, br.y, 2.2, 2.6, Color("#BA5568"))
				_px(img, int(br.x), int(br.y) - 1, Color("#E89AA8"))
			for br2 in [Vector3(15.5, 12.0, 1.0), Vector3(15.5, 8.0, 1.0), Vector3(17.5, 10.0, 1.0)]:
				_ellipse_px(img, br2.x, br2.y, 2.0, 2.5, Color("#C49D52"))
				_px(img, int(br2.x), int(br2.y) - 1, Color("#EDCF8E"))
			for br3 in [Vector3(21.0, 13.5, 1.0), Vector3(22.5, 10.5, 1.0), Vector3(19.5, 11.5, 1.0)]:
				_ellipse_px(img, br3.x, br3.y, 2.1, 2.4, Color("#268C86"))
				_px(img, int(br3.x), int(br3.y) - 1, Color("#76DBD2"))
			_outline_image(img, out_reef)
			frames.append(ImageTexture.create_from_image(img))

		"kelp_arch":
			# Carved sea-cliff basalt archway draped with gently swaying bioluminescent kelp (4 frames)
			for f in range(4):
				var img := Image.create(46, 34, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				var sw := -1.0 if (f == 1) else (1.0 if (f == 3) else 0.0)
				# Weathered carved basalt pillars & arch ring
				for t_i in range(28):
					var ang := PI + (float(t_i) / 27.0) * PI
					var ax := 23.0 + cos(ang) * 16.5
					var ay := 30.0 + sin(ang) * 21.5
					var is_top := sin(ang) < -0.55
					var scol := Color("#4B6D78") if is_top else Color("#2F4B56")
					_ellipse_px(img, ax, ay, 2.8, 2.4, scol)
					if is_top:
						_px(img, int(roundf(ax)), int(roundf(ay)) - 2, Color("#749BA6"))
				# Draped swaying dark-teal sea kelp & subtle cyan runes along arch crest
				for k_i in [4, 9, 14, 19, 23]:
					var ang2 := PI + (float(k_i) / 27.0) * PI
					var kx := 23.0 + cos(ang2) * 16.5 + sw * 0.6
					var ky := 30.0 + sin(ang2) * 21.5
					for drop in range(5):
						_px(img, int(roundf(kx + (sw if drop > 2 else 0.0))), int(roundf(ky)) + drop, Color("#1C6E6A") if drop < 3 else Color("#3ABAB0"))
					_px(img, int(roundf(kx)), int(roundf(ky)), Color("#84F2EC"))
				_outline_image(img, out_reef)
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
				_outline_image(img, out_reef)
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
			_outline_image(img, out_reef)
			frames.append(ImageTexture.create_from_image(img))

		"titan_skull":
			# Sculpted, weathered prehistoric titan fossil skull & half-buried ribcage arc
			# (warm aged-bone highlights + cool violet-gray crevices; zero cartoon white blobs!)
			var img := Image.create(58, 40, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			var b_void := Color("#1E172E")      # Deep orbital & fenestra interior cavity
			var b_crevice := Color("#453B59")   # Cool violet-gray bone crevice shade
			var b_shadow := Color("#655B70")    # Weathered cool stone-bone underside
			var b_mid := Color("#8F847B")       # Aged prehistoric fossil midtone
			var b_hi := Color("#B8AB98")        # Warm weathered limestone-bone ridge (never stark white!)
			var b_rim := Color("#CFC3AE")       # Subtle sunlit fossil crest highlight
			var dust_col := Color("#302744")    # Half-buried ossuary dust around fossil base

			# 1. Half-buried curved fossil ribcage bones arcing gracefully behind the cranium
			for rib_idx in range(3):
				var base_x := 36.0 + float(rib_idx) * 5.0
				for s in range(18):
					var t := float(s) / 17.0
					var ang := -PI * 0.85 + t * (PI * 0.72)
					var rx := base_x + cos(ang) * 11.0
					var ry := 27.0 + sin(ang) * 15.5
					var rcol := b_shadow if t > 0.65 else (b_mid if t > 0.25 else b_hi)
					_ellipse_px(img, rx, ry, 1.8, 1.5, rcol)
					if t > 0.15 and t < 0.50:
						_px(img, int(roundf(rx)), int(roundf(ry)) - 1, b_rim)

			# 2. Weathered sweeping prehistoric theropod/titan cranium (dramatic 3/4 profile facing left-down)
			# Upper braincase & heavy brow crest
			_ellipse_px(img, 28.0, 16.0, 14.0, 9.5, b_shadow)
			_ellipse_px(img, 27.0, 14.0, 12.5, 7.5, b_mid)
			_ellipse_px(img, 26.5, 11.5, 10.0, 4.2, b_hi)
			# Swept fossil cranial crest horns angling up-right
			for step in range(11):
				var t := float(step) / 10.0
				var hx := 34.0 + t * 11.5
				var hy := 11.0 - t * 6.5
				var hr := lerpf(3.2, 1.0, t)
				_ellipse_px(img, hx, hy, hr, hr * 0.82, b_mid if t > 0.45 else b_hi)
				if step < 7:
					_px(img, int(roundf(hx)), int(roundf(hy - hr * 0.6)), b_rim)
			# Secondary lower horn ridge
			for step2 in range(8):
				var t2 := float(step2) / 7.0
				var hx2 := 35.0 + t2 * 7.5
				var hy2 := 16.5 - t2 * 3.5
				_ellipse_px(img, hx2, hy2, lerpf(2.2, 0.9, t2), lerpf(1.8, 0.8, t2), b_shadow if t2 > 0.4 else b_mid)

			# Heavy elongated prehistoric snout & upper maxilla angling left-down
			_ellipse_px(img, 16.5, 22.5, 11.5, 6.2, b_shadow)
			_ellipse_px(img, 16.0, 20.5, 10.0, 4.6, b_mid)
			_ellipse_px(img, 15.0, 18.8, 7.8, 2.2, b_hi)
			# Subtle top snout ridge glint
			for sx in range(11, 24):
				var sy := int(roundf(17.0 - float(sx - 11) * 0.42))
				_px(img, sx, sy, b_rim)

			# Lower weathered jaw & fossil teeth row resting in dark ossuary slate
			_rect_px(img, 9, 27, 23, 5, b_crevice)
			_rect_px(img, 10, 28, 20, 3, b_shadow)
			# Sculpted serrated fossil fangs along upper jaw edge
			for tx in [9, 13, 17, 21, 25]:
				_rect_px(img, tx, 25, 2, 4, b_hi)
				_px(img, tx, 28, b_mid)
				_px(img, tx + 1, 25, b_crevice)

			# Deep sculpted anatomical fenestrae (cool shadowed temporal opening, eye orbit & nostril)
			# Temporal fenestra behind eye
			_ellipse_px(img, 32.5, 16.5, 3.4, 3.8, b_crevice)
			_ellipse_px(img, 32.5, 17.0, 2.2, 2.6, b_void)
			# Recessed orbital eye cavity with subtle shadowed brow ridge + faint mystical amethyst mist
			_ellipse_px(img, 23.0, 16.5, 4.2, 3.6, b_crevice)
			_ellipse_px(img, 23.0, 17.0, 2.8, 2.4, b_void)
			_px(img, 23, 17, Color("#7A52B8", 0.85))
			_px(img, 22, 17, Color("#C496FF", 0.72))
			# Antorbital fenestra & nasal cavity on snout
			_ellipse_px(img, 15.0, 20.5, 2.4, 1.8, b_crevice)
			_ellipse_px(img, 15.0, 20.8, 1.4, 1.1, b_void)
			_ellipse_px(img, 8.5, 21.8, 1.6, 1.3, b_void)

			# Hairline fossil weathering cracks & crevice shading
			for cr in [
				Vector2i(26, 10), Vector2i(27, 11), Vector2i(27, 12), Vector2i(28, 13),
				Vector2i(18, 17), Vector2i(19, 18), Vector2i(19, 19),
				Vector2i(35, 19), Vector2i(36, 20), Vector2i(37, 21),
			]:
				_px(img, cr.x, cr.y, b_crevice)

			# Half-buried ossuary rubble & slate dust mound anchoring skull into ground
			_ellipse_px(img, 24.0, 32.0, 17.5, 3.4, dust_col)
			_ellipse_px(img, 16.0, 31.5, 6.0, 2.2, Color("#4D4266"))
			_ellipse_px(img, 34.0, 31.5, 7.5, 2.2, Color("#4D4266"))

			_outline_image(img, out_ossuary)
			frames.append(ImageTexture.create_from_image(img))

		"floating_time_shard":
			# Multi-faceted bobbing amethyst & antique-gold floating crystal (4 stepped frames)
			for f in range(4):
				var img := Image.create(20, 34, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				var bob := -2 if (f == 1 or f == 2) else 0
				# Soft dark elliptical ground shadow beneath hovering shard
				_ellipse_px(img, 10.0, 29.0, 5.5, 2.0, Color(0.0, 0.0, 0.0, 0.35))
				# Faceted diamond crystal prism (4-tone amethyst + warm gold core seam)
				for y in range(6, 23):
					var dist_mid := absi(y - 14)
					var hw := maxi(0, 5 - int(floorf(float(dist_mid) * 0.62)))
					for x in range(10 - hw, 10 + hw + 1):
						var c: Color
						if x < 9:
							c = Color("#D9A84E") if y < 14 else Color("#A67732")
						elif x == 9 or x == 10:
							c = Color("#FFE6A0") if dist_mid <= 3 else Color("#B884FF")
						else:
							c = Color("#9458DC") if y < 15 else Color("#5F3499")
						_px(img, x, y + bob, c)
				# Subtle detached floating crystal sliver beside main prism
				_px(img, 15, 11 - (f % 2), Color("#C79BFF", 0.85))
				_px(img, 4, 17 + (f % 2), Color("#FFE28A", 0.82))
				_outline_image(img, out_ossuary)
				frames.append(ImageTexture.create_from_image(img))

		"accord_obelisk":
			# Weathered carved-basalt Accord obelisk with bronze pyramid cap & glowing cyan/gold glyph (2 frames)
			for f in range(2):
				var img := Image.create(20, 42, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_rect_px(img, 4, 34, 12, 5, Color("#4D425A"))
				_rect_px(img, 5, 34, 10, 1, Color("#736685"))
				_rect_px(img, 6, 8, 8, 27, Color("#2B243B"))
				_rect_px(img, 6, 8, 3, 27, Color("#453B5E"))
				# Aged bronze cap pyramid
				for y in range(3, 9):
					var hw := clampi(y - 2, 1, 4)
					_rect_px(img, 10 - hw, y, hw * 2, 1, Color("#B58648") if y > 4 else Color("#DEC07E"))
				# Etched Accord glyph down front
				var sig_c := Color("#63E2FF") if f == 0 else Color("#E8B44C")
				for sy in [12, 13, 16, 17, 18, 22, 23, 27, 28]:
					_px(img, 10, sy, sig_c)
				_px(img, 9, 17, Color("#FFF4C2"))
				_px(img, 11, 17, Color("#FFF4C2"))
				_outline_image(img, out_ossuary)
				frames.append(ImageTexture.create_from_image(img))

		"chrono_rift_pad":
			# Carved dark-obsidian & aged-bronze floor dais anchoring the layered Chrono-Rift Vortex
			for f in range(4):
				var img := Image.create(38, 26, false, Image.FORMAT_RGBA8)
				img.fill(Color(0, 0, 0, 0))
				_ellipse_px(img, 19.0, 13.0, 17.5, 11.2, Color("#241C36"))
				_ellipse_px(img, 19.0, 13.0, 15.2, 9.6, Color("#7A5834"))
				_ellipse_px(img, 19.0, 13.0, 13.8, 8.6, Color("#B5894E"))
				_ellipse_px(img, 19.0, 13.0, 12.2, 7.5, Color("#18102A"))
				var ring_c := Color("#7F4EC9") if (f % 2 == 0) else Color("#4BB8E0")
				_ellipse_px(img, 19.0, 13.0, 9.0, 5.6, ring_c)
				_ellipse_px(img, 19.0, 13.0, 5.5, 3.4, Color("#1A102E"))
				_ellipse_px(img, 19.0, 13.0, 2.8, 1.8, Color("#C8A8FF"))
				_px(img, 19, 13, Color("#FFF8DE"))
				# Rotating carved bronze cardinal rune pips
				var ang := float(f) * (PI * 0.25)
				for k in range(4):
					var a := ang + float(k) * (PI * 0.5)
					_px(img, int(roundf(19.0 + cos(a) * 11.0)), int(roundf(13.0 + sin(a) * 6.8)), Color("#E6B856"))
				_outline_image(img, out_ossuary)
				frames.append(ImageTexture.create_from_image(img))

		"junction_signpost":
			var img := Image.create(16, 22, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_rect_px(img, 7, 11, 2, 9, Color("#664324"))
			_rect_px(img, 2, 4, 12, 8, Color("#855830"))
			_rect_px(img, 3, 5, 10, 6, Color("#BC8D52"))
			_rect_px(img, 4, 6, 8, 1, Color("#4D3018"))
			_rect_px(img, 4, 8, 6, 1, Color("#4D3018"))
			_outline_image(img, out_wood)
			frames.append(ImageTexture.create_from_image(img))

		_:
			var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			_ellipse_px(img, 8.0, 8.0, 6.0, 6.0, Color("#FFBE3B"))
			_outline_image(img, out_stone_warm)
			frames.append(ImageTexture.create_from_image(img))

	_tex_frames_cache[kind] = frames
	return frames


class _AnimatedLandmarkProp extends Node2D:
	var frames: Array[ImageTexture] = []
	var frame_duration: float = 0.35
	var _sprite: Sprite2D = null
	var _accum: float = 0.0
	var _idx: int = 0

	func setup(p_frames: Array[ImageTexture], p_frame_dur: float = 0.35, foot_offset_y: float = 0.0, add_collider: bool = false, col_size: Vector2 = Vector2(16, 10), add_shadow: bool = true, flip_h: bool = false) -> void:
		frames = p_frames
		frame_duration = maxf(0.10, p_frame_dur)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.flip_h = flip_h
		if not frames.is_empty():
			_sprite.texture = frames[0]
			_sprite.offset = Vector2(0.0, roundf(-frames[0].get_size().y * 0.5 + foot_offset_y))
		add_child(_sprite)
		if add_shadow and not frames.is_empty():
			var sz := frames[0].get_size()
			var sw := clampf(sz.x * 0.86, 14.0, 52.0)
			var sh := clampf(sz.x * 0.25, 6.0, 14.0)
			var sh_y := roundf(foot_offset_y * 0.5 - (3.0 if sz.x >= 50.0 else 0.0))
			OverworldVisualPolisher2D.ensure_contact_shadow(self, sw, sh, sh_y, 0.35)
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
	z_override: int = 0,
	flip_h: bool = false
) -> Node2D:
	var frames := get_landmark_frames(kind)
	var prop := _AnimatedLandmarkProp.new()
	prop.name = "Landmark_%s_%d_%d" % [kind, int(roundf(world_pos.x)), int(roundf(world_pos.y))]
	prop.position = world_pos.round()
	prop.z_index = z_override
	var want_shadow: bool = (z_override == 0) and (kind != "chrono_rift_pad") and (kind != "floating_time_shard") and (kind != "waterfall_backdrop")
	prop.setup(frames, 0.35, foot_offset_y, add_collider, col_size, want_shadow, flip_h)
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
	var ex_rects := zone.get_building_exclusion_rects(18.0)
	# Generous doorway approach aprons so no habitat prop ever crowds a building entrance or exit tile!
	var door_aprons: Array[Rect2] = []
	for b_ch in zone.ysort_entities.get_children():
		if b_ch is OverworldBuilding:
			var bp := (b_ch as Node2D).position
			door_aprons.append(Rect2(bp.x - 30.0, bp.y - 4.0, 60.0, 48.0))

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
		for da in door_aprons:
			if da.has_point(p):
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

	var use_hd2d_3d := not zone.force_2d_bw2_view and not zone.force_2d_bw2_zones.has(zone.zone_id)
	var try_place := func(kind: String, preferred: Vector2, solid: bool, col_sz: Vector2, allow_road: bool = false, z_ord: int = 0) -> bool:
		# Never spawn invisible 2D-only StaticBody2D barriers in 3D HD-2D zones!
		var eff_solid: bool = solid and (not use_hd2d_3d)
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
				spawn_landmark(target_parent, kind, cand, eff_solid, col_sz, 2.0, z_ord)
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
			if zone.zone_id == "rimwatch_camp":
				# Rimwatch Camp: expedition Caldera Rim hub framed by warm braziers & carved monoliths (central campfire is focal!)
				for p in [Vector2(cx - 64.0, cy - 42.0), Vector2(cx + 64.0, cy - 42.0), Vector2(cx - 72.0, cy + 56.0), Vector2(cx + 72.0, cy + 56.0)]:
					if try_place.call("warden_brazier", p, true, Vector2(12, 10)): spawned += 1
				for p in [Vector2(cx - 118.0, cy - 12.0), Vector2(cx + 118.0, cy - 12.0)]:
					if try_place.call("obsidian_monolith", p, true, Vector2(14, 12)): spawned += 1
				for p in [Vector2(cx - 98.0, cy + 80.0), Vector2(cx + 98.0, cy + 80.0)]:
					if try_place.call("accord_obelisk", p, true, Vector2(14, 10)): spawned += 1
			else:
				# Sculpted weathered prehistoric fossil skulls flanking the plaza (symmetrically mirrored inward!),
				# floating amber-violet time shards, carved Accord stone obelisks, Chrono-Rift anchor pad
				var skull_left := Vector2(cx - 108.0, cy + 68.0).round()
				var skull_right := Vector2(cx + 108.0, cy + 68.0).round()
				if can_place.call(skull_left, false, 20.0):
					spawn_landmark(zone.ysort_entities, "titan_skull", skull_left, true, Vector2(36, 18), 2.0, 0, true)
					spawned += 1
				elif try_place.call("titan_skull", skull_left, true, Vector2(36, 18)):
					spawned += 1
				if can_place.call(skull_right, false, 20.0):
					spawn_landmark(zone.ysort_entities, "titan_skull", skull_right, true, Vector2(36, 18), 2.0, 0, false)
					spawned += 1
				elif try_place.call("titan_skull", skull_right, true, Vector2(36, 18)):
					spawned += 1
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
