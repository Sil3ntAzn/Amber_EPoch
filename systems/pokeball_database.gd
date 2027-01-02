class_name PokeBallDatabase
extends RefCounted

## Complete Canonical 23-Ball Registry, Official Sprite Loader, Catch Formulas & VFX Palettes
## (res://systems/pokeball_database.gd).
##
## Loads authentic TEXTURE_FILTER_NEAREST sprites fetched from PokeAPI into
## res://assets/sprites/items/balls/<ball_id>.png with exact pixel-accurate offline fallbacks.
## Preserves full backward compatibility with legacy Amber Epoch orb IDs (amber_orb, great_orb,
## ultra_orb, apex_orb, chrono_orb, quick_orb, dusk_orb, heavy_orb, lure_orb, nest_orb).

const BALL_SPRITES_DIR: String = "res://assets/sprites/items/balls"

const BALL_ORDER: Array[String] = [
	# Core Balls (4)
	"poke_ball", "great_ball", "ultra_ball", "master_ball",
	# Situational & Elemental Specialty Balls (12)
	"premier_ball", "quick_ball", "dusk_ball", "timer_ball",
	"net_ball", "dive_ball", "nest_ball", "repeat_ball",
	"luxury_ball", "heal_ball", "dream_ball", "beast_ball",
	# Apricorn / Classic Specialty Balls (7)
	"heavy_ball", "fast_ball", "level_ball", "lure_ball",
	"moon_ball", "friend_ball", "love_ball",
]

## Strict Economy Distribution Buckets
const APRICORN_BALLS: Array[String] = [
	"fast_ball", "level_ball", "lure_ball", "heavy_ball",
	"love_ball", "friend_ball", "moon_ball",
]

const MART_BALLS: Array[String] = [
	"poke_ball", "great_ball", "ultra_ball",
	"quick_ball", "dusk_ball", "timer_ball", "net_ball",
	"dive_ball", "nest_ball", "repeat_ball", "luxury_ball", "heal_ball",
]

const SPECIAL_REWARD_BALLS: Array[String] = [
	"master_ball", "dream_ball", "beast_ball",
]


static func is_apricorn_ball(raw_id: String) -> bool:
	return APRICORN_BALLS.has(normalize_ball_id(raw_id))


static func is_mart_purchasable(raw_id: String) -> bool:
	return MART_BALLS.has(normalize_ball_id(raw_id))


static func is_special_reward_ball(raw_id: String) -> bool:
	return SPECIAL_REWARD_BALLS.has(normalize_ball_id(raw_id))

const LEGACY_ALIASES: Dictionary = {
	"amber_orb": "poke_ball",
	"pokeball": "poke_ball",
	"poke_orb": "poke_ball",
	"great_orb": "great_ball",
	"ultra_orb": "ultra_ball",
	"apex_orb": "master_ball",
	"master_orb": "master_ball",
	"premier_orb": "premier_ball",
	"quick_orb": "quick_ball",
	"dusk_orb": "dusk_ball",
	"hollow_orb": "dusk_ball",
	"timer_orb": "timer_ball",
	"chrono_orb": "timer_ball",
	"net_orb": "net_ball",
	"dive_orb": "dive_ball",
	"nest_orb": "nest_ball",
	"repeat_orb": "repeat_ball",
	"luxury_orb": "luxury_ball",
	"heal_orb": "heal_ball",
	"dream_orb": "dream_ball",
	"beast_orb": "beast_ball",
	"relic_orb": "beast_ball",
	"relic_ball": "beast_ball",
	"ancient_orb": "beast_ball",
	"heavy_orb": "heavy_ball",
	"fast_orb": "fast_ball",
	"level_orb": "level_ball",
	"lure_orb": "lure_ball",
	"moon_orb": "moon_ball",
	"friend_orb": "friend_ball",
	"love_orb": "love_ball",
}

const BALL_DEFS: Dictionary = {
	"poke_ball": {
		"name": "Pokeball", "short": "Poké", "price": 200, "min_trials": 0, "tier": "core",
		"desc": "Classic red-and-white ball for catching wild creatures (1.0x).",
		"color": Color("#DC2E2A"), "trail": Color("#FF5648"), "beam": Color("#FF3B30"),
		"burst_a": Color("#FFE05C"), "burst_b": Color("#FF6A58"), "fx": "star",
	},
	"great_ball": {
		"name": "Great Ball", "short": "Great", "price": 600, "min_trials": 1, "tier": "core",
		"desc": "High-performance blue-and-red ball with a 1.5x catch rate.",
		"color": Color("#246CD8"), "trail": Color("#54A8FF"), "beam": Color("#3890FF"),
		"burst_a": Color("#7CE0FF"), "burst_b": Color("#FF4C44"), "fx": "star",
	},
	"ultra_ball": {
		"name": "Ultra Ball", "short": "Ultra", "price": 1200, "min_trials": 3, "tier": "core",
		"desc": "Ultra-performance charcoal-and-gold ball with a 2.0x catch rate.",
		"color": Color("#E8B422"), "trail": Color("#FFD644"), "beam": Color("#FFBC28"),
		"burst_a": Color("#FFF078"), "burst_b": Color("#F0A820"), "fx": "star",
	},
	"master_ball": {
		"name": "Master Ball", "short": "Master", "price": 0, "min_trials": 99, "tier": "core",
		"desc": "The ultimate purple-and-pink ball that catches any wild creature without fail (100%).",
		"color": Color("#8A34D8"), "trail": Color("#C45CFF"), "beam": Color("#B644FF"),
		"burst_a": Color("#D872FF"), "burst_b": Color("#FFE46B"), "fx": "master_burst",
	},
	"premier_ball": {
		"name": "Premier Ball", "short": "Premier", "price": 200, "min_trials": 0, "tier": "specialty",
		"desc": "A sleek commemorative white-and-red ball awarded for bulk purchases.",
		"color": Color("#E6E8EE"), "trail": Color("#FFFFFF"), "beam": Color("#FF4642"),
		"burst_a": Color("#FFFFFF"), "burst_b": Color("#FF4C48"), "fx": "star",
	},
	"quick_ball": {
		"name": "Quick Ball", "short": "Quick", "price": 1000, "min_trials": 1, "tier": "specialty",
		"desc": "Bright blue-and-yellow kinetic ball: 5x catch rate on Turn 1 / opening 15s.",
		"color": Color("#2698EC"), "trail": Color("#58D4FF"), "beam": Color("#FFE244"),
		"burst_a": Color("#FFE84C"), "burst_b": Color("#48BFFF"), "fx": "bolt",
	},
	"dusk_ball": {
		"name": "Dusk Ball", "short": "Dusk", "price": 1000, "min_trials": 1, "tier": "specialty",
		"desc": "Shadow-tuned green-and-black ball: 3x catch rate at Night or in Caves/Underground.",
		"color": Color("#28783E"), "trail": Color("#7C44B8"), "beam": Color("#64289E"),
		"burst_a": Color("#9A56E8"), "burst_b": Color("#3CD46E"), "fx": "dark_wisp",
	},
	"timer_ball": {
		"name": "Timer Ball", "short": "Timer", "price": 1000, "min_trials": 2, "tier": "specialty",
		"desc": "Chrono-calibrated ball that scales from 1x up to 4x as the battle lasts longer.",
		"color": Color("#D8362E"), "trail": Color("#F4F2EC"), "beam": Color("#FF4E42"),
		"burst_a": Color("#FFF8E8"), "burst_b": Color("#EE3830"), "fx": "clock_ring",
	},
	"net_ball": {
		"name": "Net Ball", "short": "Net", "price": 1000, "min_trials": 1, "tier": "specialty",
		"desc": "Teal lattice-mesh ball: 3.5x catch rate on Water- and Bug-type targets.",
		"color": Color("#2294A8"), "trail": Color("#4AE6F4"), "beam": Color("#28C8DC"),
		"burst_a": Color("#5CF6FF"), "burst_b": Color("#2098B4"), "fx": "teal_web",
	},
	"dive_ball": {
		"name": "Dive Ball", "short": "Dive", "price": 1000, "min_trials": 1, "tier": "specialty",
		"desc": "Ocean-blue wave ball: 3.5x catch rate in Aquatic/Coastal arenas or during Rain.",
		"color": Color("#287EE0"), "trail": Color("#70D6FF"), "beam": Color("#38A4F8"),
		"burst_a": Color("#A8ECFF"), "burst_b": Color("#2C88EE"), "fx": "water_droplet",
	},
	"nest_ball": {
		"name": "Nest Ball", "short": "Nest", "price": 1000, "min_trials": 0, "tier": "specialty",
		"desc": "Verdant forest ball: 1x to 4x catch rate on lower-level wild creatures.",
		"color": Color("#48A448"), "trail": Color("#88E86C"), "beam": Color("#5CC854"),
		"burst_a": Color("#9EF272"), "burst_b": Color("#E8C868"), "fx": "leaf",
	},
	"repeat_ball": {
		"name": "Repeat Ball", "short": "Repeat", "price": 1000, "min_trials": 2, "tier": "specialty",
		"desc": "Resonance-memory ball: 3.5x catch rate on species already registered in the Paleodex.",
		"color": Color("#E03A2E"), "trail": Color("#FFBA32"), "beam": Color("#F04432"),
		"burst_a": Color("#FFE048"), "burst_b": Color("#F03E2E"), "fx": "ring_echo",
	},
	"luxury_ball": {
		"name": "Luxury Ball", "short": "Luxury", "price": 1500, "min_trials": 2, "tier": "specialty",
		"desc": "Opulent jet-black and gold ball that doubles Friendship/Loyalty gains at Kindle Campfire.",
		"color": Color("#E6B438"), "trail": Color("#FFD858"), "beam": Color("#F4B832"),
		"burst_a": Color("#FFF088"), "burst_b": Color("#F04C38"), "fx": "gold_sparkle",
	},
	"heal_ball": {
		"name": "Heal Ball", "short": "Heal", "price": 400, "min_trials": 0, "tier": "specialty",
		"desc": "Pastel restorative ball that fully heals HP and cures status immediately on catch.",
		"color": Color("#F288BC"), "trail": Color("#FFA8D8"), "beam": Color("#78EAFF"),
		"burst_a": Color("#FF9ED2"), "burst_b": Color("#86F2FF"), "fx": "pastel_heal",
	},
	"dream_ball": {
		"name": "Dream Ball", "short": "Dream", "price": 1200, "min_trials": 3, "tier": "specialty",
		"desc": "Swirling magenta dream ball: 4x catch rate on sleeping wild targets.",
		"color": Color("#E85CA8"), "trail": Color("#FF8CD4"), "beam": Color("#B85CE8"),
		"burst_a": Color("#FF9CE0"), "burst_b": Color("#9E54E8"), "fx": "dream_mist",
	},
	"beast_ball": {
		"name": "Beast Ball", "short": "Beast", "price": 2000, "min_trials": 4, "tier": "specialty",
		"desc": "Cobalt lattice containment ball: 5x catch rate on Anomaly, Eclipse & Apex creatures.",
		"color": Color("#2256DC"), "trail": Color("#4C90FF"), "beam": Color("#3878FF"),
		"burst_a": Color("#FFE04C"), "burst_b": Color("#3C84FF"), "fx": "beast_hex",
	},
	"heavy_ball": {
		"name": "Heavy Ball", "short": "Heavy", "price": 1000, "min_trials": 2, "tier": "apricorn",
		"desc": "Riveted slate-steel ball that scales up to 4x on heavy titan & sauropod species.",
		"color": Color("#6C7688"), "trail": Color("#7A98D8"), "beam": Color("#466CC0"),
		"burst_a": Color("#88B4FF"), "burst_b": Color("#7A8498"), "fx": "anvil_ring",
	},
	"fast_ball": {
		"name": "Fast Ball", "short": "Fast", "price": 1000, "min_trials": 2, "tier": "apricorn",
		"desc": "Lightning-striped ball: 4x catch rate on high-Speed wild creatures (Base SPE >= 90).",
		"color": Color("#EA5826"), "trail": Color("#FFE03C"), "beam": Color("#FF742C"),
		"burst_a": Color("#FFF058"), "burst_b": Color("#FF6428"), "fx": "bolt",
	},
	"level_ball": {
		"name": "Level Ball", "short": "Level", "price": 1000, "min_trials": 2, "tier": "apricorn",
		"desc": "Gold-and-crimson chevron ball: scales up to 8x when your active fighter outlevels the target.",
		"color": Color("#F0C028"), "trail": Color("#FFE048"), "beam": Color("#E8422C"),
		"burst_a": Color("#FFE658"), "burst_b": Color("#E63A2C"), "fx": "star",
	},
	"lure_ball": {
		"name": "Lure Ball", "short": "Lure", "price": 1000, "min_trials": 1, "tier": "apricorn",
		"desc": "Tidewater angler's ball: 4x catch rate on fished & aquatic wild encounters.",
		"color": Color("#248AC8"), "trail": Color("#62D8FF"), "beam": Color("#2EA4E8"),
		"burst_a": Color("#78ECFF"), "burst_b": Color("#EE4238"), "fx": "water_droplet",
	},
	"moon_ball": {
		"name": "Moon Ball", "short": "Moon", "price": 1000, "min_trials": 2, "tier": "apricorn",
		"desc": "Midnight crescent ball: 4x catch rate on Moon-line, nocturnal & Eclipse creatures.",
		"color": Color("#2A3A64"), "trail": Color("#F8DA48"), "beam": Color("#5478D8"),
		"burst_a": Color("#FFE466"), "burst_b": Color("#6888F0"), "fx": "crescent",
	},
	"friend_ball": {
		"name": "Friend Ball", "short": "Friend", "price": 1000, "min_trials": 1, "tier": "apricorn",
		"desc": "Leaf-green Apricorn ball that immediately sets starting Loyalty/Friendship to 200.",
		"color": Color("#48A444"), "trail": Color("#82E668"), "beam": Color("#64D858"),
		"burst_a": Color("#94F26E"), "burst_b": Color("#FF5648"), "fx": "leaf",
	},
	"love_ball": {
		"name": "Love Ball", "short": "Love", "price": 1000, "min_trials": 2, "tier": "apricorn",
		"desc": "Soft-pink heart ball: 8x catch rate on same-species opposite-gender targets.",
		"color": Color("#F282B4"), "trail": Color("#FFA4D0"), "beam": Color("#FF72B4"),
		"burst_a": Color("#FFA2D2"), "burst_b": Color("#FFF2F8"), "fx": "pink_heart",
	},
}

const AQUATIC_ZONE_KEYWORDS: PackedStringArray = [
	"water", "coast", "ocean", "sea", "beach", "shore", "pier", "dock", "river", "lake",
	"lagoon", "marsh", "bog", "tide", "reef", "estuary", "island", "fishing",
]

const MOON_SPECIES_IDS: PackedStringArray = [
	"clefairy", "clefable", "jigglypuff", "wigglytuff", "nidoran_f", "nidorina", "nidoqueen",
	"nidoran_m", "nidorino", "nidoking", "skitty", "delcatty", "munna", "musharna",
	"umbreon", "lunatone", "murkrow", "honchkrow", "gastly", "haunter", "gengar",
	"amberglow", "sapshell", "nocturaptor", "lunadon", "eclipse_lugia", "shadow_lugia",
]

static var _base_img_cache: Dictionary = {}
static var _variant_tex_cache: Dictionary = {}
static var _icon_tex_cache: Dictionary = {}


static func normalize_ball_id(raw_id: String) -> String:
	var clean := raw_id.strip_edges().to_lower()
	if clean.is_empty():
		return "poke_ball"
	if BALL_DEFS.has(clean):
		return clean
	if LEGACY_ALIASES.has(clean):
		return str(LEGACY_ALIASES[clean])
	return "poke_ball"


static func is_ball_item(raw_id: String) -> bool:
	var clean := raw_id.strip_edges().to_lower()
	return BALL_DEFS.has(clean) or LEGACY_ALIASES.has(clean)


## Combine old reward IDs and current shop IDs for display only.
## Purchases and throws still use the actual inventory keys.
static func owned_quantity(inventory: Dictionary, item_id: String) -> int:
	if not is_ball_item(item_id):
		return int(inventory.get(item_id, 0))
	var canonical := normalize_ball_id(item_id)
	var total := int(inventory.get(canonical, 0))
	for alias in LEGACY_ALIASES:
		if LEGACY_ALIASES[alias] == canonical:
			total += int(inventory.get(alias, 0))
	return total


static func get_ball_def(raw_id: String) -> Dictionary:
	var cid := normalize_ball_id(raw_id)
	return BALL_DEFS.get(cid, BALL_DEFS["poke_ball"]) as Dictionary


static func get_display_name(raw_id: String) -> String:
	return str(get_ball_def(raw_id).get("name", "Pokeball"))


static func get_short_name(raw_id: String) -> String:
	return str(get_ball_def(raw_id).get("short", "Poké"))


static func get_vfx_profile(raw_id: String) -> Dictionary:
	var d := get_ball_def(raw_id)
	return {
		"ball_id": normalize_ball_id(raw_id),
		"color": d.get("color", Color("#DC2E2A")) as Color,
		"trail": d.get("trail", Color("#FF5648")) as Color,
		"beam": d.get("beam", Color("#FF3B30")) as Color,
		"burst_a": d.get("burst_a", Color("#FFE05C")) as Color,
		"burst_b": d.get("burst_b", Color("#FF6A58")) as Color,
		"fx": str(d.get("fx", "star")),
	}


static func get_sprite_path(raw_id: String) -> String:
	return "%s/%s.png" % [BALL_SPRITES_DIR, normalize_ball_id(raw_id)]


static func _load_base_ball_image(canonical_id: String) -> Image:
	if _base_img_cache.has(canonical_id):
		return _base_img_cache[canonical_id] as Image

	var path := "%s/%s.png" % [BALL_SPRITES_DIR, canonical_id]
	var img: Image = null
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			img = (res as Texture2D).get_image()
	if img == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var loaded := Image.new()
			if loaded.load(abs_path) == OK:
				img = loaded

	if img != null and not img.is_empty():
		var copy_img := img.duplicate() as Image
		if copy_img.get_format() != Image.FORMAT_RGBA8:
			copy_img.convert(Image.FORMAT_RGBA8)
		if copy_img.get_width() != 16 or copy_img.get_height() != 16:
			copy_img.resize(16, 16, Image.INTERPOLATE_NEAREST)
		_base_img_cache[canonical_id] = copy_img
		return copy_img

	# Offline pixel-accurate fallback if sprite asset is absent
	var fb := _build_fallback_ball_image(canonical_id)
	_base_img_cache[canonical_id] = fb
	return fb


static func get_ball_texture(raw_id: String, locked_dark: bool = false, glow_button: bool = false) -> ImageTexture:
	var cid := normalize_ball_id(raw_id)
	var key := "%s_%s_%s" % [cid, "L" if locked_dark else "N", "G" if glow_button else "W"]
	if _variant_tex_cache.has(key):
		return _variant_tex_cache[key] as ImageTexture

	var base := _load_base_ball_image(cid)
	var img := base.duplicate() as Image
	if locked_dark:
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				var c := img.get_pixel(x, y)
				if c.a > 0.1:
					img.set_pixel(x, y, Color(c.r * 0.72, c.g * 0.72, c.b * 0.76, c.a))
	if glow_button:
		# Subtle glowing amber-gold latch core during wobbles / lock-in
		var glow_c := Color("#FFE672")
		for py in [8, 9]:
			for px in [7, 8]:
				if px < img.get_width() and py < img.get_height() and img.get_pixel(px, py).a > 0.5:
					img.set_pixel(px, py, glow_c)
	var tex := ImageTexture.create_from_image(img)
	_variant_tex_cache[key] = tex
	return tex


static func get_ball_icon(raw_id: String, size_px: int = 10, fainted_grey: bool = false) -> ImageTexture:
	var cid := normalize_ball_id(raw_id)
	var sz := clampi(size_px, 6, 32)
	var key := "%s_%d_%s" % [cid, sz, "F" if fainted_grey else "A"]
	if _icon_tex_cache.has(key):
		return _icon_tex_cache[key] as ImageTexture

	var base := _load_base_ball_image(cid)
	var img := base.duplicate() as Image
	if fainted_grey:
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				var c := img.get_pixel(x, y)
				if c.a > 0.1:
					var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
					img.set_pixel(x, y, Color(lum * 0.55, lum * 0.55, lum * 0.60, c.a * 0.80))
	if img.get_width() != sz or img.get_height() != sz:
		img.resize(sz, sz, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)
	_icon_tex_cache[key] = tex
	return tex


static func _build_fallback_ball_image(cid: String) -> Image:
	var d := get_ball_def(cid)
	var top_mid: Color = d.get("color", Color("#DC2E2A")) as Color
	var top_hi := top_mid.lightened(0.28)
	var top_dk := top_mid.darkened(0.26)
	var bot_mid := Color("#F4F0E8")
	var bot_sh := Color("#CFCAC0")
	var band_col := Color("#14161D")
	var accent: Color = d.get("burst_a", Color("#FFE05C")) as Color
	if cid == "luxury_ball" or cid == "dusk_ball":
		bot_mid = Color("#242830")
		bot_sh = Color("#14171E")
	elif cid == "quick_ball" or cid == "beast_ball":
		bot_mid = top_mid
		bot_sh = top_dk
	if cid == "premier_ball":
		band_col = Color("#DC2A28")
	elif cid == "luxury_ball":
		band_col = Color("#E6B438")
	elif cid == "heal_ball":
		band_col = Color("#44C4E8")

	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color("#12141B")
	for y in range(16):
		for x in range(16):
			var dx := float(x) - 7.5
			var dy := float(y) - 7.5
			var dist := sqrt(dx * dx + dy * dy)
			if dist > 7.45:
				continue
			if dist >= 6.35:
				img.set_pixel(x, y, ink)
			elif y == 7 or y == 8:
				img.set_pixel(x, y, band_col)
			elif y < 7:
				var col := top_hi if (dy < -2.4 and dx < -1.0) else (top_dk if (dx > 2.8 or dy > -1.0) else top_mid)
				if y in [3, 4] and x in [4, 5, 10, 11] and cid != "poke_ball" and cid != "premier_ball":
					col = accent
				img.set_pixel(x, y, col)
			else:
				img.set_pixel(x, y, bot_sh if (dy > 3.0 or dx > 3.0) else bot_mid)
	for y in range(6, 10):
		for x in range(6, 10):
			if (x == 6 or x == 9) and (y == 6 or y == 9):
				continue
			img.set_pixel(x, y, ink if (x == 6 or x == 9 or y == 6 or y == 9) else Color("#FAF8F4"))
	return img


static func compute_ball_multiplier(
	raw_ball_id: String,
	enemy_species_id: String,
	enemy_level: int,
	enemy_status: int,
	battle_context: Dictionary = {},
	is_first_throw: bool = false
) -> float:
	var cid := normalize_ball_id(raw_ball_id)
	var sp := enemy_species_id.strip_edges().to_lower()
	var sp_data: Dictionary = GameState.get_species_data(sp) if GameState != null else {}
	var enc: Dictionary = battle_context.get("encounter", {}) as Dictionary
	var elapsed_sec: float = float(battle_context.get("battle_elapsed_sec", 0.0))

	var bal_cfg: BalanceConfig = BalanceConfig.get_active()
	match cid:
		"poke_ball", "premier_ball", "luxury_ball", "heal_ball", "friend_ball":
			return 1.0
		"great_ball":
			return 1.5
		"ultra_ball":
			return 2.0
		"master_ball":
			return 255.0
		"quick_ball":
			var is_bs: bool = bool(battle_context.get("back_strike", false)) or bool(battle_context.get("is_back_strike", false))
			if bool(battle_context.get("is_turn_based", false)):
				var tb_turn := int(battle_context.get("turn_based_turn", 1))
				return 5.0 if (tb_turn <= 1 or is_bs) else 1.0
			# Waiting to throw the first ball must not stop the arena clock.
			var opening := elapsed_sec <= 15.0 if battle_context.has("battle_elapsed_sec") else is_first_throw
			return 5.0 if (opening or is_bs) else 1.0
		"dusk_ball":
			var is_night: bool = (TimeOfDayManager != null and TimeOfDayManager.current_phase == "night") or bool(battle_context.get("is_night", false))
			var zstr := (str(battle_context.get("habitat_id", "")) + " " + str(battle_context.get("zone_id", "")) + " " + str(GameState.current_zone_id if GameState != null else "")).to_lower()
			var is_cave: bool = bool(battle_context.get("is_cave", false)) or bool(battle_context.get("is_underground", false))
			if not is_cave:
				for kw in OrbArtisan.DARK_OR_CAVE_ZONE_KEYWORDS:
					if zstr.find(kw) >= 0:
						is_cave = true
						break
			return bal_cfg.dusk_ball_mult if (is_night or is_cave) else 1.0
		"timer_ball":
			var turn_equiv: float = float(battle_context.get("turns_elapsed", 0)) if bool(battle_context.get("is_turn_based", false)) else maxf(elapsed_sec / 6.0, float(battle_context.get("turns_elapsed", 0)))
			return clampf(1.0 + turn_equiv * 0.3, 1.0, 4.0)
		"net_ball":
			var types_arr: Array = enc.get("types", sp_data.get("types", [])) as Array
			for t in types_arr:
				var ts := str(t).strip_edges().to_lower()
				if ts == "water" or ts == "bug":
					return 3.5
			return 1.0
		"dive_ball":
			var weather_str := str(battle_context.get("weather", "")).to_lower()
			if weather_str.is_empty() and GameState != null:
				weather_str = str(GameState.current_weather).to_lower()
			var is_rain := weather_str.contains("rain") or (GameState != null and GameState.active_weather == GameState.Weather.RAIN)
			var is_fished := bool(battle_context.get("from_fishing", false)) or str(battle_context.get("source", "")).to_lower() == "fishing"
			var dive_zone := str(battle_context.get("zone_id", ""))
			if dive_zone.is_empty() and str(battle_context.get("habitat_id", "")).is_empty() and GameState != null:
				dive_zone = str(GameState.current_zone_id)
			var zstr := (str(battle_context.get("habitat_id", "")) + " " + str(battle_context.get("arena_theme", "")) + " " + dive_zone).to_lower()
			var is_aquatic := is_fished or is_rain
			if not is_aquatic:
				for kw in AQUATIC_ZONE_KEYWORDS:
					if zstr.find(kw) >= 0:
						is_aquatic = true
						break
			return 3.5 if is_aquatic else 1.0
		"nest_ball":
			var lv := clampi(enemy_level, 1, 40)
			return clampf(float(41 - lv) / 10.0, 1.0, 4.0) if lv <= 30 else 1.0
		"repeat_ball":
			var already_caught := false
			if GameState != null:
				var dex_e: Dictionary = GameState.paleodex.get(sp, {}) as Dictionary
				already_caught = bool(dex_e.get("caught", false))
			return 3.5 if already_caught else 1.0
		"dream_ball":
			return 4.0 if enemy_status == ArenaBattler.StatusCondition.SLEEP else 1.0
		"beast_ball":
			var raw_lower := raw_ball_id.strip_edges().to_lower()
			var is_ub: bool = bool(enc.get("is_ultra_beast", battle_context.get("is_ultra_beast", false))) \
				or bool(sp_data.get("is_ultra_beast", false)) \
				or (GameState != null and GameState.has_method("is_ultra_beast") and GameState.is_ultra_beast(sp))
			if raw_lower in ["relic_orb", "relic_ball", "ancient_orb"]:
				var is_relic_target: bool = is_ub \
					or bool(enc.get("is_legendary", battle_context.get("is_legendary", false))) \
					or bool(enc.get("is_alpha", battle_context.get("is_alpha", false))) \
					or bool(enc.get("is_ancient_paradox", battle_context.get("is_ancient_paradox", false))) \
					or bool(sp_data.get("is_legendary", false)) \
					or bool(sp_data.get("is_mythical", false)) \
					or bool(sp_data.get("is_fossil", false)) \
					or bool(sp_data.get("is_ancient_paradox", false))
				return 5.0 if is_relic_target else 1.0
			return 5.0 if is_ub else 0.2
		"heavy_ball":
			var wt := float(enc.get("weight_kg", sp_data.get("weight_kg", 0.0)))
			if wt <= 0.0:
				var wt_hg := float(enc.get("weight_hg", sp_data.get("weight_hg", 0.0)))
				if wt_hg > 0.0:
					wt = wt_hg / 10.0
			if bool(enc.get("is_alpha", battle_context.get("is_alpha", false))) or OrbArtisan.HEAVY_SPECIES_IDS.has(sp):
				wt = maxf(wt, 320.0)
			if wt >= 300.0:
				return bal_cfg.heavy_ball_tier3_mult
			if wt >= 200.0:
				return bal_cfg.heavy_ball_tier2_mult
			if wt >= 100.0:
				return bal_cfg.heavy_ball_tier1_mult
			return 1.0
		"fast_ball":
			var bstats: Dictionary = enc.get("base_stats", sp_data.get("base_stats", {})) as Dictionary
			var base_spe := int(bstats.get("spd", bstats.get("spe", bstats.get("speed", 60))))
			return bal_cfg.fast_ball_mult if base_spe >= 90 else 1.0
		"level_ball":
			var player_lv := int(battle_context.get("active_player_level", 0))
			if player_lv <= 0:
				var lead_m := _get_first_non_egg_party_member()
				if not lead_m.is_empty():
					player_lv = int(lead_m.get("level", 5))
			var tgt_lv := maxi(1, enemy_level)
			if player_lv >= tgt_lv * 4:
				return 8.0
			if player_lv >= tgt_lv * 2:
				return 4.0
			if player_lv > tgt_lv:
				return 2.0
			return 1.0
		"lure_ball":
			var is_fished := bool(battle_context.get("from_fishing", false)) or str(battle_context.get("source", "")).to_lower() == "fishing"
			var lure_zone := str(battle_context.get("zone_id", ""))
			if lure_zone.is_empty() and str(battle_context.get("habitat_id", "")).is_empty() and GameState != null:
				lure_zone = str(GameState.current_zone_id)
			var zstr := (str(battle_context.get("habitat_id", "")) + " " + str(battle_context.get("arena_theme", "")) + " " + lure_zone).to_lower()
			var is_aquatic := is_fished
			if not is_aquatic:
				for kw in AQUATIC_ZONE_KEYWORDS:
					if zstr.find(kw) >= 0:
						is_aquatic = true
						break
			return 4.0 if is_aquatic else 1.0
		"moon_ball":
			var anom := str(enc.get("anomaly_variant", battle_context.get("anomaly_variant", ""))).strip_edges().to_upper()
			if anom == "ECLIPSE" or MOON_SPECIES_IDS.has(sp):
				return 4.0
			return 1.0
		"love_ball":
			var p_sp := str(battle_context.get("active_player_species_id", "")).strip_edges().to_lower()
			var p_gen := str(battle_context.get("active_player_gender", "")).strip_edges().to_upper()
			if p_sp.is_empty():
				var lead_love := _get_first_non_egg_party_member()
				if not lead_love.is_empty():
					p_sp = str(lead_love.get("species_id", "")).strip_edges().to_lower()
					p_gen = str(lead_love.get("gender", "M")).strip_edges().to_upper()
			var e_gen := str(enc.get("gender", battle_context.get("enemy_gender", "F"))).strip_edges().to_upper()
			var opposite := (p_gen == "M" and e_gen == "F") or (p_gen == "F" and e_gen == "M")
			return 8.0 if (not p_sp.is_empty() and p_sp == sp and opposite) else 1.0
		_:
			return 1.0


static func _get_first_non_egg_party_member() -> Dictionary:
	if GameState == null or GameState.party.is_empty():
		return {}
	var fallback: Dictionary = {}
	for m_v in GameState.party:
		if not (m_v is Dictionary):
			continue
		var md: Dictionary = m_v as Dictionary
		if bool(md.get("is_egg", false)):
			continue
		if int(md.get("hp", 0)) > 0:
			return md
		if fallback.is_empty():
			fallback = md
	return fallback


static func apply_post_catch_ball_effects(caught_mon: Dictionary, raw_ball_id: String) -> void:
	## Persists caught_ball_id and executes immediate post-catch perks (Heal Ball, Friend Ball).
	var cid := normalize_ball_id(raw_ball_id)
	caught_mon["caught_ball_id"] = cid
	match cid:
		"heal_ball":
			caught_mon["hp"] = int(caught_mon.get("max_hp", caught_mon.get("hp", 50)))
			caught_mon["status"] = ""
			caught_mon["status_name"] = ""
		"friend_ball":
			caught_mon["friendship"] = maxi(200, int(caught_mon.get("friendship", 70)))


static func get_friendship_gain_multiplier(mon: Dictionary) -> int:
	return 2 if normalize_ball_id(str(mon.get("caught_ball_id", ""))) == "luxury_ball" else 1
