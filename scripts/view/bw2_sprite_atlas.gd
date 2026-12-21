class_name BW2SpriteAtlas
extends RefCounted

## Shared pixel-art texture helper slicing transparent 64x64 BW2 sprites from
## res://assets/atlases/real_dinos_atlas.png and caching trainer/portrait/building textures.

const DINO_ATLAS_PATH := "res://assets/atlases/real_dinos_atlas.png"
const CUSTOM_SPRITES_CUTOUT_DIR := "res://assets/sprites/cutouts/"
const CUSTOM_SPRITES_DIR := "res://assets/sprites/"
const CELL_SIZE := 64

# Maps species_id -> 64x64 slot index inside real_dinos_atlas.png (512x64 = 8 slots)
# Used as fallback for Mesozoic starters / 3 Legendary Fossils until standalone PNGs exist.
# 0: Pyroraptor (Fire), 1: Spinosurge (Water), 2: Triceroot (Grass), 3: Voltraptor (Electric),
# 4: Nautilore (Water/Rock), 5: Ankylosteel/Calderex (Fire/Steel), 6: Aurevoir (Grass/Psychic), 7: Quetzalquaza (Dragon/Flying)
const SPECIES_ATLAS_SLOTS: Dictionary = {
	"kindlony": 0,
	"pyroraptor": 0,
	"finnyx": 1,
	"spinosurge": 1,
	"cycylo": 2,
	"triceroot": 2,
	"voltraptor": 3,
	"tidalyx": 4,
	"nautilore": 4,
	"ambershell": 4,
	"pyrodon": 5,
	"calderex": 5,
	"ankylosteel": 5,
	"verdalo": 6,
	"gondwaroot": 6,
	"aurevoir": 6,
	"quetzalquaza": 7,
	"ignition_fossil": 5,
	"conduit_fossil": 3,
	"extinction_fossil": 7,
}

static var _atlas_tex: Texture2D = null
static var _species_cache: Dictionary = {}


static func clear_cache() -> void:
	_species_cache.clear()


static func resolve_standalone_species_path(species_id: String) -> String:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return ""
	# 0. Dedicated Chonk 2.0 Cinnamoroll front sprite (res://assets/pokemon/chonk/chonk_2_0_front.png)
	if key == "chonk_2_0":
		var chonk_front := "res://assets/pokemon/chonk/chonk_2_0_front.png"
		if ResourceLoader.exists(chonk_front) or FileAccess.file_exists(chonk_front):
			return chonk_front
	# 0b. Operation Synapse Tyranid bio-forms (res://assets/pokemon/tyranids/<species_id>.png)
	if TyranidSpeciesDB.is_tyranid(key):
		var tyr_front := "res://assets/pokemon/tyranids/%s.png" % key
		if ResourceLoader.exists(tyr_front) or FileAccess.file_exists(tyr_front):
			return tyr_front
	# 0c. Prehistoric Amber Otter Line (#052 Ottebble -> #053 Lutrickle -> #054 Enhydrug)
	if OtterLineSpeciesDB.is_otter_line(key):
		var ot_key := OtterLineSpeciesDB.resolve_species_id(key)
		var ot_front := "res://assets/pokemon/otter_line/%s.png" % ot_key
		if ResourceLoader.exists(ot_front) or FileAccess.file_exists(ot_front):
			return ot_front
	# 1. Prefer 96x96 transparent cutouts generated from custom showcase art
	var cutout_path := "%s%s.png" % [CUSTOM_SPRITES_CUTOUT_DIR, key]
	if ResourceLoader.exists(cutout_path) or FileAccess.file_exists(cutout_path):
		return cutout_path
	# 2. Direct standalone PNG drop-in (e.g. kindlony.png, finnyx.png, cycylo.png)
	var direct_path := "%s%s.png" % [CUSTOM_SPRITES_DIR, key]
	if ResourceLoader.exists(direct_path) or FileAccess.file_exists(direct_path):
		return direct_path
	# 3. Ported official Infinite Fusion Triple Fusion sprite (assets/sprites/triple_fusions/<id>.png)
	var triple_path := TriCoreRegistry.get_if_triple_sprite_path(key, false)
	if not triple_path.is_empty():
		return triple_path
	return ""


static func get_species_texture(species_id: String) -> Texture2D:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return null
	if key == "apex_shadow_ho_oh":
		key = "shadow_ho_oh"

	if _species_cache.has(key):
		return _species_cache[key]

	# 1. Check standalone custom Mesozoic PNG (assets/sprites/cutouts/<id>.png -> assets/sprites/<id>.png)
	var standalone_path := resolve_standalone_species_path(key)
	if not standalone_path.is_empty():
		var standalone_tex := load_tex(standalone_path)
		if standalone_tex != null:
			_species_cache[key] = standalone_tex
			return standalone_tex

	# 1b. Ported Infinite Fusion Manifest Sprite (res://data/if_sprite_manifest.json via SpriteRegistry)
	if SpriteRegistry.has_manifest_entry(key):
		var if_tex: Texture2D = SpriteRegistry.get_battle_sprite(key, 0, false)
		if if_tex != null:
			_species_cache[key] = if_tex
			return if_tex

	# 2. Check on-demand LRU ported Pokémon sprite (sidecar or res://)
	var ported_tex: Texture2D = PortedDexLoader.get_base_sprite(key)
	if ported_tex != null:
		return ported_tex

	# 2b. Procedural Gen 5 pixel-art sprites for Tree-Exclusive Mesozoic Botany species
	var tree_sp_tex := _build_tree_exclusive_species_texture(key)
	if tree_sp_tex != null:
		_species_cache[key] = tree_sp_tex
		return tree_sp_tex

	# 2c. Infinite Fusion composite IDs (<head>.<body> or <head>_<body>, e.g. tyranitar_dragonite)
	var fusion_tex := _resolve_composite_fusion_texture(key)
	if fusion_tex != null:
		_species_cache[key] = fusion_tex
		return fusion_tex

	# 3. Fallback to 8-slot Mesozoic dino atlas (starters & 3 Legendary Fossils)
	if _atlas_tex == null and ResourceLoader.exists(DINO_ATLAS_PATH):
		_atlas_tex = load(DINO_ATLAS_PATH)

	if _atlas_tex != null:
		var slot: int = int(SPECIES_ATLAS_SLOTS.get(key, -1))
		if slot < 0:
			push_warning("[BW2SpriteAtlas] Missing standalone/ported sprite for '%s'; falling back to atlas slot 0." % key)
			slot = 0
		var region := AtlasTexture.new()
		region.atlas = _atlas_tex
		region.region = Rect2(slot * CELL_SIZE, 0, CELL_SIZE, CELL_SIZE)
		_species_cache[key] = region
		return region

	return null


static func get_slot_texture(slot_index: int) -> Texture2D:
	var cache_key := "__slot_%d" % slot_index
	if _species_cache.has(cache_key):
		return _species_cache[cache_key]
	if _atlas_tex == null and ResourceLoader.exists(DINO_ATLAS_PATH):
		_atlas_tex = load(DINO_ATLAS_PATH)
	if _atlas_tex == null:
		return null
	var clamped := clampi(slot_index, 0, 7)
	var region := AtlasTexture.new()
	region.atlas = _atlas_tex
	region.region = Rect2(clamped * CELL_SIZE, 0, CELL_SIZE, CELL_SIZE)
	_species_cache[cache_key] = region
	return region


static func load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func _build_tree_exclusive_species_texture(species_id: String) -> Texture2D:
	## Crisp 64x64 TEXTURE_FILTER_NEAREST Gen 5-style pixel art for the 9 Tree-Exclusive Mesozoic species
	## (used automatically unless an external PNG exists in res://assets/sprites/cutouts/<id>.png).
	const PALETTES: Dictionary = {
		"microrapt":   { "shape": "raptor",    "main": Color(0.24, 0.68, 0.34), "hi": Color(0.56, 0.88, 0.44), "dk": Color(0.12, 0.38, 0.20), "accent": Color(0.96, 0.78, 0.24), "eye": Color(1.0, 0.86, 0.18) },
		"trilobug":    { "shape": "beetle",    "main": Color(0.54, 0.46, 0.34), "hi": Color(0.76, 0.66, 0.48), "dk": Color(0.32, 0.26, 0.18), "accent": Color(0.46, 0.78, 0.26), "eye": Color(0.98, 0.42, 0.22) },
		"archaoplume": { "shape": "raptor",    "main": Color(0.18, 0.74, 0.52), "hi": Color(0.46, 0.94, 0.68), "dk": Color(0.08, 0.42, 0.30), "accent": Color(0.98, 0.44, 0.24), "eye": Color(1.0, 0.92, 0.32) },
		"sapshell":    { "shape": "beetle",    "main": Color(0.52, 0.28, 0.64), "hi": Color(0.76, 0.46, 0.88), "dk": Color(0.30, 0.14, 0.40), "accent": Color(0.96, 0.74, 0.18), "eye": Color(0.42, 0.98, 0.52) },
		"amberglow":   { "shape": "dragonfly", "main": Color(0.98, 0.74, 0.18), "hi": Color(1.00, 0.94, 0.56), "dk": Color(0.58, 0.34, 0.08), "accent": Color(0.34, 0.94, 1.00), "eye": Color(0.22, 0.92, 1.0) },
		"nectaraptor": { "shape": "raptor",    "main": Color(0.84, 0.52, 0.16), "hi": Color(1.00, 0.78, 0.34), "dk": Color(0.46, 0.24, 0.08), "accent": Color(0.46, 0.86, 0.34), "eye": Color(0.98, 0.32, 0.24) },
		"resinmaw":    { "shape": "beetle",    "main": Color(0.68, 0.42, 0.18), "hi": Color(0.98, 0.74, 0.28), "dk": Color(0.36, 0.20, 0.08), "accent": Color(1.00, 0.86, 0.36), "eye": Color(0.98, 0.28, 0.20) },
		"cycadwing":   { "shape": "dragonfly", "main": Color(0.26, 0.72, 0.42), "hi": Color(0.54, 0.94, 0.64), "dk": Color(0.12, 0.40, 0.22), "accent": Color(0.86, 0.96, 1.00), "eye": Color(1.0, 0.72, 0.22) },
		"gildodon":    { "shape": "sauropod",  "main": Color(0.98, 0.78, 0.24), "hi": Color(1.00, 0.95, 0.64), "dk": Color(0.66, 0.44, 0.12), "accent": Color(0.98, 0.62, 0.84), "eye": Color(0.24, 0.76, 0.98) },
	}
	if not PALETTES.has(species_id):
		return null
	var p: Dictionary = PALETTES[species_id] as Dictionary
	var main: Color = p["main"] as Color
	var hi: Color = p["hi"] as Color
	var dk: Color = p["dk"] as Color
	var acc: Color = p["accent"] as Color
	var eye: Color = p["eye"] as Color
	var ink := Color(0.08, 0.06, 0.07, 1.0)

	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var paint_ellipse := func(cx: float, cy: float, rx: float, ry: float, col: Color, hi_col: Color, dk_col: Color) -> void:
		for y in range(maxi(1, int(cy - ry) - 1), mini(63, int(cy + ry) + 2)):
			for x in range(maxi(1, int(cx - rx) - 1), mini(63, int(cx + rx) + 2)):
				var dx := (float(x) - cx) / maxf(1.0, rx)
				var dy := (float(y) - cy) / maxf(1.0, ry)
				if dx * dx + dy * dy <= 1.0:
					var c := hi_col if dy < -0.35 else (dk_col if dy > 0.42 else col)
					img.set_pixel(x, y, c)

	var shape := str(p["shape"])
	match shape:
		"raptor":
			# Feathered gliding canopy raptor / nectaraptor
			paint_ellipse.call(22.0, 39.0, 12.0, 6.0, dk, main, dk) # Tail plume
			paint_ellipse.call(33.0, 36.0, 11.0, 9.0, main, hi, dk) # Torso
			paint_ellipse.call(26.0, 26.0, 13.0, 5.5, acc, hi, main) # Back gliding wing
			paint_ellipse.call(43.0, 23.0, 8.5, 6.5, main, hi, dk) # Head + crest
			paint_ellipse.call(38.0, 16.0, 6.0, 3.2, acc, hi, acc) # Feather crest
			paint_ellipse.call(50.0, 24.0, 4.5, 2.5, acc, hi, dk) # Beak/snout
			paint_ellipse.call(31.0, 49.0, 3.2, 7.5, dk, main, dk) # Hind leg 1
			paint_ellipse.call(39.0, 49.0, 3.2, 7.5, main, hi, dk) # Hind leg 2
			img.set_pixel(45, 22, eye); img.set_pixel(46, 22, eye); img.set_pixel(45, 21, Color.WHITE)
		"beetle":
			# Armored dome carapace + crystal mandibles
			paint_ellipse.call(32.0, 37.0, 16.0, 12.0, main, hi, dk) # Domed shell
			paint_ellipse.call(32.0, 30.0, 11.0, 5.0, acc, hi, main) # Amber/shale ridge
			paint_ellipse.call(45.0, 41.0, 7.5, 6.0, dk, main, dk) # Head shield
			paint_ellipse.call(52.0, 38.0, 5.0, 2.4, acc, hi, dk) # Upper jaw/horn
			paint_ellipse.call(51.0, 44.0, 4.2, 2.0, acc, hi, dk) # Lower jaw
			for lx in [21.0, 29.0, 37.0]:
				paint_ellipse.call(lx, 50.0, 2.6, 5.5, dk, main, dk)
			img.set_pixel(46, 40, eye); img.set_pixel(47, 40, eye)
		"dragonfly":
			# Glowing prehistoric dragonfly / amber firefly-wasp
			paint_ellipse.call(24.0, 23.0, 14.0, 4.5, acc, Color.WHITE, acc) # Rear wing top
			paint_ellipse.call(40.0, 22.0, 13.0, 4.5, acc, Color.WHITE, acc) # Front wing top
			paint_ellipse.call(26.0, 31.0, 11.0, 3.5, acc, hi, acc) # Lower wing
			paint_ellipse.call(20.0, 41.0, 11.0, 4.0, main, hi, dk) # Segmented abdomen
			paint_ellipse.call(34.0, 36.0, 9.0, 6.5, main, hi, dk) # Thorax
			paint_ellipse.call(45.0, 33.0, 6.5, 6.0, hi, Color.WHITE, main) # Head
			img.set_pixel(47, 32, eye); img.set_pixel(48, 32, eye); img.set_pixel(47, 31, Color.WHITE)
		_:
			# Gildodon: golden-amber baby sauropod/ankylosaur with radiant sap crystals!
			paint_ellipse.call(17.0, 41.0, 9.5, 4.5, main, hi, dk) # Clubbed amber tail
			paint_ellipse.call(31.0, 39.0, 14.0, 10.5, main, hi, dk) # Armored round body
			paint_ellipse.call(27.0, 28.0, 5.0, 4.5, acc, Color.WHITE, acc) # Crystal sap back dome 1
			paint_ellipse.call(35.0, 28.0, 5.5, 5.0, acc, Color.WHITE, acc) # Crystal sap back dome 2
			paint_ellipse.call(44.0, 29.0, 5.0, 9.0, main, hi, dk) # Graceful neck
			paint_ellipse.call(47.0, 21.0, 7.0, 5.5, hi, Color.WHITE, main) # Friendly head
			paint_ellipse.call(43.0, 15.0, 4.0, 2.8, acc, Color.WHITE, acc) # Fairy-amber crown
			for lx in [24.0, 30.0, 38.0, 43.0]:
				paint_ellipse.call(lx, 50.0, 3.0, 6.5, dk, main, dk)
			img.set_pixel(49, 20, eye); img.set_pixel(50, 20, eye); img.set_pixel(49, 19, Color.WHITE)

	# Crisp 1px Gen 5 dark ink outline pass
	var outline_pts: Array[Vector2i] = []
	for y in range(1, 63):
		for x in range(1, 63):
			if img.get_pixel(x, y).a > 0.1:
				continue
			if img.get_pixel(x - 1, y).a > 0.1 or img.get_pixel(x + 1, y).a > 0.1 or img.get_pixel(x, y - 1).a > 0.1 or img.get_pixel(x, y + 1).a > 0.1:
				outline_pts.append(Vector2i(x, y))
	for pt in outline_pts:
		img.set_pixel(pt.x, pt.y, ink)

	return ImageTexture.create_from_image(img)


static func _resolve_composite_fusion_texture(key: String) -> Texture2D:
	## Resolves composite Infinite Fusion IDs (<head>.<body> or <head>_<body>, e.g. tyranitar_dragonite)
	## via FusionSpriteLoader so UI cards and icons never fall back to atlas slot 0 with a warning.
	if key.contains("."):
		var dot_parts := key.split(".", false)
		if dot_parts.size() == 2:
			var h_id := dot_parts[0]
			var b_id := dot_parts[1]
			if FusionSpriteLoader.resolve_dex_id(h_id) > 0 and FusionSpriteLoader.resolve_dex_id(b_id) > 0:
				var f_tex := FusionSpriteLoader.load_fusion_sprite(h_id, b_id, "badass", 0, true)
				if f_tex != null:
					return f_tex
	if key.contains("_"):
		var search_from := 1
		while true:
			var split_idx := key.find("_", search_from)
			if split_idx < 0 or split_idx >= key.length() - 1:
				break
			var left := key.substr(0, split_idx)
			var right := key.substr(split_idx + 1)
			var h_dex := FusionSpriteLoader.resolve_dex_id(left)
			var b_dex := FusionSpriteLoader.resolve_dex_id(right)
			if h_dex > 0 and b_dex > 0:
				var f_tex := FusionSpriteLoader.load_fusion_sprite(left, right, "badass", 0, true)
				if f_tex != null:
					return f_tex
			var left_standalone := resolve_standalone_species_path(left)
			if not left_standalone.is_empty() and (b_dex > 0 or not resolve_standalone_species_path(right).is_empty()):
				var st_tex := load_tex(left_standalone)
				if st_tex != null:
					return st_tex
			search_from = split_idx + 1
	return null
