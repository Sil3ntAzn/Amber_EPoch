class_name ShinyVisuals
extends RefCounted

## Unified Shiny Palette-Swap & Golden 4-Point Star Sparkle VFX Helper (2D UI + 3D HD-2D).
## - Checks res://assets/sprites/shiny/<id>.png first for dedicated canon Shiny PNGs.
## - Falls back to deterministic species-keyed ShinyPaletteSwap shaders (preserving
##   TEXTURE_FILTER_NEAREST & crisp 1px dark outlines) with handcrafted bespoke schemes
##   for original Mesozoic starters and natives.

const SHADER_3D_PATH: String = "res://shaders/ShinyPaletteSwap.gdshader"
const SHADER_2D_PATH: String = "res://shaders/shiny_palette_swap_2d.gdshader"
const CURATED_PALETTES_JSON_PATH: String = "res://data/shiny_palettes.json"
const STAR_TEX_PATH: String = "res://assets/vfx/shiny_star_4pt.png"
const STAR_8PT_TEX_PATH: String = "res://assets/vfx/shiny_star_8pt.png"
const SHINY_BADGE_CHAR: String = "✦"
const SHINY_GOLD_COLOR: Color = Color(1.0, 0.84, 0.28, 1.0)
const SHINY_CYAN_COLOR: Color = Color(0.42, 0.94, 1.0, 1.0)
const ALPHA_GLOW_COLOR: Color = Color(1.0, 0.26, 0.14, 1.0)
const ALPHA_AMBER_COLOR: Color = Color(1.0, 0.56, 0.14, 1.0)
const ALPHA_SCALE_MULT: float = 1.35

# Handcrafted signature alternate color schemes for Mesozoic natives & starters
const SIGNATURE_SHINY_PALETTES: Dictionary = {
	# Obsidian-Gold Kindlony
	"kindlony": { "hue_shift": 0.11, "sat_mult": 0.62, "val_mult": 0.86, "accent": Color(1.0, 0.82, 0.22), "accent_mix": 0.44 },
	"pyrodon": { "hue_shift": 0.10, "sat_mult": 0.68, "val_mult": 0.88, "accent": Color(1.0, 0.80, 0.20), "accent_mix": 0.42 },
	# Crimson-Pearl Finnyx
	"finnyx": { "hue_shift": 0.44, "sat_mult": 1.15, "val_mult": 1.06, "accent": Color(0.98, 0.86, 0.88), "accent_mix": 0.34 },
	"tidalyx": { "hue_shift": 0.46, "sat_mult": 1.12, "val_mult": 1.04, "accent": Color(0.96, 0.78, 0.84), "accent_mix": 0.34 },
	# Autumn-Amber Cycylo
	"cycylo": { "hue_shift": -0.24, "sat_mult": 1.24, "val_mult": 1.02, "accent": Color(1.0, 0.58, 0.16), "accent_mix": 0.38 },
	"verdalo": { "hue_shift": -0.26, "sat_mult": 1.20, "val_mult": 1.02, "accent": Color(0.98, 0.56, 0.18), "accent_mix": 0.36 },
	# Triassic Basin & Honey/Weather Exclusives
	"ambree": { "hue_shift": 0.44, "sat_mult": 0.35, "val_mult": 1.18, "accent": Color(0.62, 0.94, 1.0), "accent_mix": 0.42 },
	"microrapt": { "hue_shift": 0.34, "sat_mult": 1.18, "val_mult": 1.04, "accent": Color(0.36, 0.94, 0.88), "accent_mix": 0.28 },
	"velorix": { "hue_shift": -0.32, "sat_mult": 1.22, "val_mult": 1.05, "accent": Color(0.86, 0.48, 1.0), "accent_mix": 0.30 },
	"archaoplume": { "hue_shift": 0.52, "sat_mult": 1.22, "val_mult": 1.08, "accent": Color(1.0, 0.86, 0.36), "accent_mix": 0.32 },
	"trilobug": { "hue_shift": 0.28, "sat_mult": 1.16, "val_mult": 1.06, "accent": Color(0.34, 0.90, 1.0), "accent_mix": 0.30 },
	"sapshell": { "hue_shift": 0.62, "sat_mult": 1.14, "val_mult": 1.06, "accent": Color(0.96, 0.48, 0.78), "accent_mix": 0.30 },
	"gildodon": { "hue_shift": 0.18, "sat_mult": 0.86, "val_mult": 1.12, "accent": Color(0.96, 0.98, 1.0), "accent_mix": 0.40 },
	"amberglow": { "hue_shift": 0.48, "sat_mult": 1.24, "val_mult": 1.08, "accent": Color(0.28, 0.96, 1.0), "accent_mix": 0.36 },
	"nectaraptor": { "hue_shift": -0.36, "sat_mult": 1.20, "val_mult": 1.04, "accent": Color(1.0, 0.42, 0.72), "accent_mix": 0.32 },
	"resinmaw": { "hue_shift": 0.38, "sat_mult": 1.15, "val_mult": 1.02, "accent": Color(0.42, 1.0, 0.64), "accent_mix": 0.30 },
	"cycadwing": { "hue_shift": -0.22, "sat_mult": 1.22, "val_mult": 1.06, "accent": Color(1.0, 0.72, 0.26), "accent_mix": 0.32 },
	"ashenmaw": { "hue_shift": 0.56, "sat_mult": 1.26, "val_mult": 1.08, "accent": Color(0.24, 0.82, 1.0), "accent_mix": 0.38 },
	"monsoodon": { "hue_shift": -0.40, "sat_mult": 1.22, "val_mult": 1.05, "accent": Color(1.0, 0.68, 0.28), "accent_mix": 0.34 },
	"fulgurops": { "hue_shift": 0.30, "sat_mult": 1.24, "val_mult": 1.08, "accent": Color(1.0, 0.36, 0.56), "accent_mix": 0.36 },
	"audino": { "hue_shift": 0.72, "sat_mult": 1.18, "val_mult": 1.04, "accent": Color(0.84, 0.54, 0.98), "accent_mix": 0.32 },
	"chansey": { "hue_shift": 0.32, "sat_mult": 1.12, "val_mult": 1.02, "accent": Color(0.56, 0.94, 0.58), "accent_mix": 0.34 },
	# Canon Legendary & Mythical Shiny Palettes (fallback when no dedicated shiny PNG exists)
	"groudon": { "hue_shift": 0.14, "sat_mult": 1.06, "val_mult": 1.06, "accent": Color(0.95, 0.84, 0.22), "accent_mix": 0.44 },
	"kyurem": { "hue_shift": 0.20, "sat_mult": 1.24, "val_mult": 0.98, "accent": Color(0.92, 0.38, 0.86), "accent_mix": 0.38 },
	"rayquaza": { "hue_shift": -0.34, "sat_mult": 0.30, "val_mult": 0.56, "accent": Color(1.0, 0.84, 0.24), "accent_mix": 0.46 },
	"quetzalquaza": { "hue_shift": -0.34, "sat_mult": 0.26, "val_mult": 0.50, "accent": Color(1.0, 0.84, 0.22), "accent_mix": 0.50 },
	"kyogre": { "hue_shift": 0.24, "sat_mult": 1.18, "val_mult": 1.05, "accent": Color(0.96, 0.44, 0.86), "accent_mix": 0.40 },
	"dialga": { "hue_shift": -0.14, "sat_mult": 1.16, "val_mult": 1.04, "accent": Color(0.32, 0.94, 0.80), "accent_mix": 0.38 },
	"palkia": { "hue_shift": -0.05, "sat_mult": 1.32, "val_mult": 1.02, "accent": Color(0.98, 0.52, 0.82), "accent_mix": 0.36 },
	"giratina": { "hue_shift": 0.46, "sat_mult": 1.12, "val_mult": 1.06, "accent": Color(0.34, 0.86, 1.0), "accent_mix": 0.42 },
	"mewtwo": { "hue_shift": 0.36, "sat_mult": 1.22, "val_mult": 1.04, "accent": Color(0.42, 0.96, 0.48), "accent_mix": 0.36 },
	"jirachi": { "hue_shift": -0.12, "sat_mult": 1.20, "val_mult": 1.04, "accent": Color(1.0, 0.36, 0.32), "accent_mix": 0.38 },
	"deoxys": { "hue_shift": 0.145, "sat_mult": 1.24, "val_mult": 1.14, "accent": Color(1.0, 0.90, 0.22), "accent_mix": 0.62 },
	"deoxys_normal": { "hue_shift": 0.145, "sat_mult": 1.24, "val_mult": 1.14, "accent": Color(1.0, 0.90, 0.22), "accent_mix": 0.62 },
	"deoxys_attack": { "hue_shift": 0.145, "sat_mult": 1.24, "val_mult": 1.14, "accent": Color(1.0, 0.90, 0.22), "accent_mix": 0.62 },
	"deoxys_defense": { "hue_shift": 0.145, "sat_mult": 1.24, "val_mult": 1.14, "accent": Color(1.0, 0.90, 0.22), "accent_mix": 0.62 },
	"deoxys_speed": { "hue_shift": 0.145, "sat_mult": 1.24, "val_mult": 1.14, "accent": Color(1.0, 0.90, 0.22), "accent_mix": 0.62 },
	# 13 Original Amber Epoch Legendaries & Mythicals (+ 4 Primal Awakening Forms)
	"pyrotitan":         { "hue_shift": 0.52, "sat_mult": 1.22, "val_mult": 1.06, "accent": Color("#38D8FF"), "accent_mix": 0.44 },
	"pyrotitan_primal":  { "hue_shift": 0.52, "sat_mult": 1.26, "val_mult": 1.08, "accent": Color("#62EEFF"), "accent_mix": 0.48 },
	"zephyrodon":        { "hue_shift": 0.16, "sat_mult": 1.18, "val_mult": 1.08, "accent": Color("#FFD648"), "accent_mix": 0.42 },
	"zephyrodon_primal": { "hue_shift": 0.16, "sat_mult": 1.24, "val_mult": 1.10, "accent": Color("#FFF07C"), "accent_mix": 0.48 },
	"kretaclaw":         { "hue_shift": 0.64, "sat_mult": 1.16, "val_mult": 1.04, "accent": Color("#8A7CFF"), "accent_mix": 0.42 },
	"kretaclaw_primal":  { "hue_shift": 0.64, "sat_mult": 1.22, "val_mult": 1.08, "accent": Color("#B69CFF"), "accent_mix": 0.48 },
	"glaciopleur":       { "hue_shift": 0.34, "sat_mult": 1.20, "val_mult": 1.08, "accent": Color("#98FFDC"), "accent_mix": 0.40 },
	"fulguiraptor":      { "hue_shift": 0.44, "sat_mult": 1.24, "val_mult": 1.08, "accent": Color("#46F4FF"), "accent_mix": 0.44 },
	"mireloth":          { "hue_shift": 0.26, "sat_mult": 1.18, "val_mult": 1.05, "accent": Color("#6AF088"), "accent_mix": 0.42 },
	"sylvasaur":         { "hue_shift": 0.12, "sat_mult": 1.22, "val_mult": 1.06, "accent": Color("#FFB652"), "accent_mix": 0.40 },
	"bronzolith":        { "hue_shift": 0.48, "sat_mult": 1.16, "val_mult": 1.06, "accent": Color("#5AE8C8"), "accent_mix": 0.44 },
	"aetherwing":        { "hue_shift": 0.84, "sat_mult": 1.22, "val_mult": 1.06, "accent": Color("#FF88D8"), "accent_mix": 0.44 },
	"ochregeist":        { "hue_shift": 0.38, "sat_mult": 1.20, "val_mult": 1.08, "accent": Color("#4CF2D4"), "accent_mix": 0.46 },
	"ambrix":            { "hue_shift": 0.46, "sat_mult": 1.22, "val_mult": 1.08, "accent": Color("#62F6FF"), "accent_mix": 0.44 },
	"chicxulux":         { "hue_shift": 0.58, "sat_mult": 1.24, "val_mult": 1.08, "accent": Color("#48D6FF"), "accent_mix": 0.46 },
	"accordia":          { "hue_shift": 0.10, "sat_mult": 1.18, "val_mult": 1.08, "accent": Color("#FFE870"), "accent_mix": 0.42 },
	"accordia_primal":   { "hue_shift": 0.10, "sat_mult": 1.24, "val_mult": 1.10, "accent": Color("#FFF49C"), "accent_mix": 0.48 },
	"fossil_tricore_sovereign": { "hue_shift": 0.52, "sat_mult": 1.24, "val_mult": 1.08, "accent": Color("#62ECFF"), "accent_mix": 0.46 },
	"kyurem_original":          { "hue_shift": 0.14, "sat_mult": 1.22, "val_mult": 1.10, "accent": Color("#FFE870"), "accent_mix": 0.44 },
	"kyuzekram":                { "hue_shift": 0.14, "sat_mult": 1.22, "val_mult": 1.10, "accent": Color("#FFE870"), "accent_mix": 0.44 },
	# 8 Official Pokémon Infinite Fusion Legendary/Mythical Triple Fusions
	"zekyushiram":              { "hue_shift": 0.18, "sat_mult": 1.24, "val_mult": 1.08, "accent": Color("#FFD862"), "accent_mix": 0.40 },
	"zapmolcuno":               { "hue_shift": 0.42, "sat_mult": 1.22, "val_mult": 1.06, "accent": Color("#FF64B8"), "accent_mix": 0.36 },
	"paldiatina":               { "hue_shift": 0.48, "sat_mult": 1.18, "val_mult": 1.06, "accent": Color("#4CF2E8"), "accent_mix": 0.40 },
	"kyodonquaza":              { "hue_shift": 0.72, "sat_mult": 1.16, "val_mult": 0.94, "accent": Color("#FFD64A"), "accent_mix": 0.42 },
	"enraicune":                { "hue_shift": 0.32, "sat_mult": 1.20, "val_mult": 1.04, "accent": Color("#58E4FF"), "accent_mix": 0.38 },
	"regiregi":                 { "hue_shift": 0.56, "sat_mult": 1.22, "val_mult": 1.04, "accent": Color("#6AF4B8"), "accent_mix": 0.38 },
	"mewdeosect":               { "hue_shift": 0.24, "sat_mult": 1.24, "val_mult": 1.08, "accent": Color("#FFE652"), "accent_mix": 0.42 },
	"mewlebichi":               { "hue_shift": 0.62, "sat_mult": 1.20, "val_mult": 1.06, "accent": Color("#FF7AD2"), "accent_mix": 0.38 },
}

static var _shader_3d_cache: Shader = null
static var _shader_2d_cache: Shader = null
static var _star_tex_cache: Texture2D = null
static var _star_8pt_tex_cache: Texture2D = null
static var _curated_palettes_loaded: bool = false
static var _curated_palettes: Dictionary = {}


static func reload_curated_palettes() -> void:
	_curated_palettes.clear()
	_curated_palettes_loaded = true
	if not FileAccess.file_exists(CURATED_PALETTES_JSON_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CURATED_PALETTES_JSON_PATH))
	if not (parsed is Dictionary):
		return
	var root := parsed as Dictionary
	var raw_map: Variant = root.get("palettes", root)
	if not (raw_map is Dictionary):
		return
	for raw_k in (raw_map as Dictionary).keys():
		var val: Variant = (raw_map as Dictionary)[raw_k]
		if not (val is Dictionary):
			continue
		var d := val as Dictionary
		var s_hex := str(d.get("shadow", "")).strip_edges()
		var m_hex := str(d.get("midtone", "")).strip_edges()
		var h_hex := str(d.get("highlight", "")).strip_edges()
		if s_hex.is_empty() or m_hex.is_empty() or h_hex.is_empty():
			continue
		if not Color.html_is_valid(s_hex) or not Color.html_is_valid(m_hex) or not Color.html_is_valid(h_hex):
			continue
		var key := str(raw_k).strip_edges().to_lower()
		_curated_palettes[key] = {
			"theme": str(d.get("theme", "")),
			"shadow": Color.html(s_hex),
			"midtone": Color.html(m_hex),
			"highlight": Color.html(h_hex),
			"shadow_hex": s_hex,
			"midtone_hex": m_hex,
			"highlight_hex": h_hex,
		}


static func _ensure_curated_palettes() -> void:
	if not _curated_palettes_loaded:
		reload_curated_palettes()


static func has_curated_palette(species_id: String) -> bool:
	_ensure_curated_palettes()
	var key := species_id.strip_edges().to_lower()
	return _curated_palettes.has(key)


static func get_curated_palette(species_id: String) -> Dictionary:
	_ensure_curated_palettes()
	var key := species_id.strip_edges().to_lower()
	if _curated_palettes.has(key):
		return (_curated_palettes[key] as Dictionary).duplicate()
	return {}


static func apply_curated_palette_to_material(mat: ShaderMaterial, species_id: String) -> bool:
	if mat == null:
		return false
	mat.set_shader_parameter("shiny_flash", 0.0)
	var pal := get_curated_palette(species_id)
	if pal.is_empty():
		mat.set_shader_parameter("use_curated_palette", false)
		return false
	mat.set_shader_parameter("use_curated_palette", true)
	mat.set_shader_parameter("shiny_shadow", pal["shadow"] as Color)
	mat.set_shader_parameter("shiny_midtone", pal["midtone"] as Color)
	mat.set_shader_parameter("shiny_highlight", pal["highlight"] as Color)
	return true


static func get_shiny_sprite_path(species_id: String) -> String:
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return ""
	if key == "chonk_2_0":
		var chonk_shiny := "res://assets/pokemon/chonk/chonk_2_0_shiny.png"
		if ResourceLoader.exists(chonk_shiny) or FileAccess.file_exists(chonk_shiny):
			return chonk_shiny
	var tyranid_shiny := "res://assets/pokemon/tyranids/%s_shiny.png" % key
	if ResourceLoader.exists(tyranid_shiny) or FileAccess.file_exists(tyranid_shiny):
		return tyranid_shiny
	var otter_shiny := "res://assets/pokemon/otter_line/%s_shiny.png" % key
	if ResourceLoader.exists(otter_shiny) or FileAccess.file_exists(otter_shiny):
		return otter_shiny
	for p in [
		"res://assets/sprites/battlers/shiny/%s.png" % key,
		"res://assets/sprites/shiny/%s.png" % key,
	]:
		if ResourceLoader.exists(p):
			return p
	return ""


static func compute_tier3_hue_shift(species_id: String) -> float:
	## Deterministic Tier-3 hue shift from hash(species_id) strictly clamped to [0.22, 0.78]
	## so no normal species ever receives a barely noticeable shiny coloration.
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		key = "shiny"
	var h: int = absi(key.hash()) % 561
	return clampf(0.22 + (float(h) / 1000.0), 0.22, 0.78)


static func load_dedicated_shiny_texture(species_id: String) -> Texture2D:
	var p := get_shiny_sprite_path(species_id)
	if p.is_empty():
		return null
	return ResourceLoader.load(p) as Texture2D


static func get_palette_params(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	if SIGNATURE_SHINY_PALETTES.has(key):
		return (SIGNATURE_SHINY_PALETTES[key] as Dictionary).duplicate()
	# Deterministic Tier-3 hash-seeded distinct shiny palette per species_id ([0.22, 0.78] hue + 0.15 sat lift)
	var hue_step: float = compute_tier3_hue_shift(key)
	var h: int = absi(key.hash())
	var sat_m: float = 1.15 + float((h >> 5) % 10) * 0.01
	var val_m: float = 1.00 + float((h >> 9) % 10) * 0.01
	var accent_h: float = fmod(hue_step + 0.18, 1.0)
	var accent_col := Color.from_hsv(accent_h, 0.68, 0.98, 1.0)
	return {
		"hue_shift": hue_step,
		"sat_mult": sat_m,
		"sat_boost": 0.15,
		"val_mult": val_m,
		"accent": accent_col,
		"accent_mix": 0.26,
	}


static func _get_shader_2d() -> Shader:
	if _shader_2d_cache == null and ResourceLoader.exists(SHADER_2D_PATH):
		_shader_2d_cache = ResourceLoader.load(SHADER_2D_PATH) as Shader
	return _shader_2d_cache


static func _get_shader_3d() -> Shader:
	if _shader_3d_cache == null and ResourceLoader.exists(SHADER_3D_PATH):
		_shader_3d_cache = ResourceLoader.load(SHADER_3D_PATH) as Shader
	return _shader_3d_cache


static func make_shiny_material_2d(species_id: String) -> ShaderMaterial:
	var sh := _get_shader_2d()
	if sh == null:
		return null
	var params := get_palette_params(species_id)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("hue_shift", float(params.get("hue_shift", 0.28)))
	mat.set_shader_parameter("sat_mult", float(params.get("sat_mult", 1.12)))
	mat.set_shader_parameter("val_mult", float(params.get("val_mult", 1.04)))
	mat.set_shader_parameter("accent_tint", params.get("accent", SHINY_GOLD_COLOR) as Color)
	mat.set_shader_parameter("accent_mix", float(params.get("accent_mix", 0.26)))
	mat.set_shader_parameter("shimmer_strength", 0.14)
	apply_curated_palette_to_material(mat, species_id)
	return mat


static func make_shiny_material_3d(species_id: String, tex: Texture2D, flip_h: bool = false, custom_shader: Shader = null) -> ShaderMaterial:
	var sh := custom_shader if custom_shader != null else _get_shader_3d()
	if sh == null or tex == null:
		return null
	var params := get_palette_params(species_id)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("hue_shift", float(params.get("hue_shift", 0.28)))
	mat.set_shader_parameter("sat_mult", float(params.get("sat_mult", 1.12)))
	mat.set_shader_parameter("val_mult", float(params.get("val_mult", 1.04)))
	mat.set_shader_parameter("accent_tint", params.get("accent", SHINY_GOLD_COLOR) as Color)
	mat.set_shader_parameter("accent_mix", float(params.get("accent_mix", 0.26)))
	mat.set_shader_parameter("flip_x", 1.0 if flip_h else 0.0)
	mat.set_shader_parameter("shimmer_strength", 0.16)
	mat.set_shader_parameter("modulate_color", Color.WHITE)
	if apply_curated_palette_to_material(mat, species_id):
		var pal := get_curated_palette(species_id)
		mat.set_shader_parameter("accent_tint", pal["highlight"] as Color)
	return mat


static func apply_palette_to_image(src_img: Image, species_id: String) -> Image:
	## Deterministic CPU shiny palette tint for circular HUD portrait medallions when no dedicated shiny PNG exists.
	if src_img == null or src_img.is_empty():
		return src_img
	var img := src_img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var curated := get_curated_palette(species_id)
	if not curated.is_empty():
		var sh_c := curated["shadow"] as Color
		var mid_c := curated["midtone"] as Color
		var hi_c := curated["highlight"] as Color
		var sh_dark := Color(sh_c.r * 0.62, sh_c.g * 0.62, sh_c.b * 0.62, 1.0)
		var sh_mid := sh_c.lerp(mid_c, 0.32)
		var mid_hi := mid_c.lerp(hi_c, 0.32)
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				var c := img.get_pixel(x, y)
				if c.a < 0.20:
					continue
				var luma := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				if luma < 0.12:
					continue
				var out_c: Color
				if luma < 0.42:
					var t0 := clampf((luma - 0.12) / 0.30, 0.0, 1.0)
					t0 = t0 * t0 * (3.0 - 2.0 * t0)
					out_c = sh_dark.lerp(sh_mid, t0)
				elif luma < 0.74:
					var t1 := clampf((luma - 0.42) / 0.32, 0.0, 1.0)
					t1 = t1 * t1 * (3.0 - 2.0 * t1)
					out_c = sh_mid.lerp(mid_hi, t1)
				else:
					var t2 := clampf((luma - 0.74) / 0.26, 0.0, 1.0)
					t2 = t2 * t2 * (3.0 - 2.0 * t2)
					out_c = mid_hi.lerp(hi_c, t2)
				out_c.a = c.a
				img.set_pixel(x, y, out_c)
		return img

	var params := get_palette_params(species_id)
	var h_shift := float(params.get("hue_shift", 0.28))
	var s_mult := float(params.get("sat_mult", 1.12))
	var v_mult := float(params.get("val_mult", 1.04))
	var acc := params.get("accent", SHINY_GOLD_COLOR) as Color
	var acc_mix := float(params.get("accent_mix", 0.26))
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			if c.a < 0.20:
				continue
			# Preserve crisp dark outlines and pure eye whites
			if c.v < 0.17 or (c.s < 0.10 and c.v > 0.88):
				continue
			var nh := fposmod(c.h + h_shift, 1.0)
			var ns := clampf(c.s * s_mult, 0.0, 1.0)
			var nv := clampf(c.v * v_mult, 0.0, 1.0)
			var shifted := Color.from_hsv(nh, ns, nv, c.a)
			var out_c := shifted.lerp(Color(acc.r, acc.g, acc.b, c.a), acc_mix * clampf(c.s, 0.15, 1.0))
			out_c.a = c.a
			img.set_pixel(x, y, out_c)
	return img


static func apply_to_canvas_item(node: CanvasItem, species_id: String, is_shiny: bool) -> bool:
	## Applies dedicated shiny PNG or deterministic 2D ShinyPaletteSwap shader to TextureRect/Sprite2D.
	if not is_instance_valid(node):
		return false
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_shiny:
		node.material = null
		node.modulate = Color.WHITE
		return false
	var dedicated := load_dedicated_shiny_texture(species_id)
	if dedicated != null:
		if node is TextureRect:
			(node as TextureRect).texture = dedicated
		elif node is Sprite2D:
			(node as Sprite2D).texture = dedicated
		node.material = null
		node.modulate = Color.WHITE
		return true
	var mat := make_shiny_material_2d(species_id)
	node.material = mat
	node.modulate = Color.WHITE
	return mat != null


static func apply_to_sprite_3d(sp: Sprite3D, species_id: String, is_shiny: bool, flip_h: bool = false) -> bool:
	## Applies dedicated shiny PNG or deterministic 3D ShinyPaletteSwap.gdshader to Sprite3D.
	if not is_instance_valid(sp):
		return false
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if not is_shiny:
		sp.material_override = null
		return false
	var dedicated := load_dedicated_shiny_texture(species_id)
	if dedicated != null:
		sp.texture = dedicated
		sp.material_override = null
		return true
	if sp.texture == null:
		return false
	var mat := make_shiny_material_3d(species_id, sp.texture, flip_h)
	sp.material_override = mat
	return mat != null


static func get_star_particle_texture() -> Texture2D:
	if _star_tex_cache != null:
		return _star_tex_cache
	if ResourceLoader.exists(STAR_TEX_PATH):
		_star_tex_cache = ResourceLoader.load(STAR_TEX_PATH) as Texture2D
		if _star_tex_cache != null:
			return _star_tex_cache
	# Crisp procedural 4-point golden star fallback
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in range(12):
		img.set_pixel(6, i, Color(1.0, 0.88, 0.36, 1.0))
		img.set_pixel(i, 6, Color(1.0, 0.88, 0.36, 1.0))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			img.set_pixel(6 + dx, 6 + dy, Color(1.0, 0.99, 0.92, 1.0))
	_star_tex_cache = ImageTexture.create_from_image(img)
	return _star_tex_cache


static func get_star_8pt_particle_texture() -> Texture2D:
	if _star_8pt_tex_cache != null:
		return _star_8pt_tex_cache
	if ResourceLoader.exists(STAR_8PT_TEX_PATH):
		_star_8pt_tex_cache = ResourceLoader.load(STAR_8PT_TEX_PATH) as Texture2D
		if _star_8pt_tex_cache != null:
			return _star_8pt_tex_cache
	# Crisp procedural 8-point golden-cyan starburst fallback
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in range(1, 15):
		img.set_pixel(8, i, Color(1.0, 0.88, 0.34, 1.0))
		img.set_pixel(i, 8, Color(1.0, 0.88, 0.34, 1.0))
	for d in range(-4, 5):
		img.set_pixel(8 + d, 8 + d, Color(0.45, 0.94, 1.0, 0.95))
		img.set_pixel(8 + d, 8 - d, Color(0.45, 0.94, 1.0, 0.95))
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if abs(dx) + abs(dy) <= 2:
				img.set_pixel(8 + dx, 8 + dy, Color(1.0, 0.99, 0.92, 1.0))
	_star_8pt_tex_cache = ImageTexture.create_from_image(img)
	return _star_8pt_tex_cache


static func make_shiny_star8_particles_3d(one_shot_burst: bool = true, radius_m: float = 1.12) -> GPUParticles3D:
	## Secondary expanding ring of crisp 8-point golden-cyan pixel stars paired with 4-point stars!
	var gpu := GPUParticles3D.new()
	gpu.name = "ShinyStar8PtBurstParticles"
	gpu.amount = 18 if one_shot_burst else 14
	gpu.lifetime = 0.95 if one_shot_burst else 1.35
	gpu.one_shot = one_shot_burst
	gpu.explosiveness = 0.95 if one_shot_burst else 0.12
	gpu.local_coords = false
	gpu.emitting = true

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	proc.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
	proc.emission_ring_height = 0.45 if one_shot_burst else 1.1
	proc.emission_ring_radius = radius_m
	proc.emission_ring_inner_radius = radius_m * 0.62
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 180.0 if one_shot_burst else 48.0
	proc.gravity = Vector3(0.0, -0.30 if one_shot_burst else 0.28, 0.0)
	proc.initial_velocity_min = 2.0 if one_shot_burst else 0.35
	proc.initial_velocity_max = 3.6 if one_shot_burst else 0.80
	proc.orbit_velocity_min = -0.25
	proc.orbit_velocity_max = 0.25
	proc.scale_min = 0.90
	proc.scale_max = 1.65 if one_shot_burst else 1.35

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 0.99, 0.92, 1.0),
		Color(0.56, 0.96, 1.0, 1.0),
		Color(1.0, 0.84, 0.26, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	proc.color_ramp = gtex
	gpu.process_material = proc

	var qm := QuadMesh.new()
	qm.size = Vector2(0.46, 0.46) if one_shot_burst else Vector2(0.36, 0.36)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = get_star_8pt_particle_texture()
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.90, 0.44)
	mat.emission_energy_multiplier = 1.65
	qm.material = mat
	gpu.draw_pass_1 = qm
	return gpu


static func make_shiny_sparkle_particles_3d(one_shot_burst: bool = false, radius_m: float = 0.72) -> GPUParticles3D:
	## Creates a crisp golden & white 4-point pixel-art star GPUParticles3D ring!
	## one_shot_burst=true -> dramatic Battle send-out/reveal starburst ring
	## one_shot_burst=false -> continuous Let's Go! swirling overworld Shiny aura
	var gpu := GPUParticles3D.new()
	gpu.name = "ShinyStarBurstParticles" if one_shot_burst else "ShinyOverworldAuraParticles"
	gpu.amount = 26 if one_shot_burst else 24
	gpu.lifetime = 0.88 if one_shot_burst else 1.25
	gpu.one_shot = one_shot_burst
	gpu.explosiveness = 0.92 if one_shot_burst else 0.08
	gpu.local_coords = false
	gpu.emitting = true

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	proc.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
	proc.emission_ring_height = 0.35 if one_shot_burst else 1.05
	proc.emission_ring_radius = radius_m
	proc.emission_ring_inner_radius = radius_m * 0.45
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 180.0 if one_shot_burst else 42.0
	proc.gravity = Vector3(0.0, -0.45 if one_shot_burst else 0.35, 0.0)
	proc.initial_velocity_min = 1.8 if one_shot_burst else 0.35
	proc.initial_velocity_max = 3.2 if one_shot_burst else 0.85
	proc.orbit_velocity_min = 0.15 if one_shot_burst else 0.48
	proc.orbit_velocity_max = 0.30 if one_shot_burst else 0.90
	proc.scale_min = 0.85
	proc.scale_max = 1.48 if one_shot_burst else 1.38

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 0.99, 0.90, 1.0),
		Color(1.0, 0.86, 0.32, 1.0),
		Color(1.0, 0.74, 0.18, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.58, 1.0])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	proc.color_ramp = gtex
	gpu.process_material = proc

	var qm := QuadMesh.new()
	qm.size = Vector2(0.36, 0.36) if one_shot_burst else Vector2(0.34, 0.34)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = get_star_particle_texture()
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.88, 0.38)
	mat.emission_energy_multiplier = 1.55
	qm.material = mat
	gpu.draw_pass_1 = qm
	return gpu


static func make_alpha_aura_particles_3d(radius_m: float = 0.72) -> GPUParticles3D:
	## Pulsing crimson-amber Apex / Alpha aura GPUParticles3D rising aggressively around Alpha spawns!
	var gpu := GPUParticles3D.new()
	gpu.name = "AlphaCrimsonAuraParticles"
	gpu.amount = 22
	gpu.lifetime = 0.95
	gpu.one_shot = false
	gpu.explosiveness = 0.10
	gpu.local_coords = false
	gpu.emitting = true

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	proc.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
	proc.emission_ring_height = 0.45
	proc.emission_ring_radius = radius_m
	proc.emission_ring_inner_radius = radius_m * 0.42
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 24.0
	proc.gravity = Vector3(0.0, 1.6, 0.0)
	proc.initial_velocity_min = 0.75
	proc.initial_velocity_max = 1.75
	proc.scale_min = 0.78
	proc.scale_max = 1.42

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 0.42, 0.16, 0.98),
		Color(0.95, 0.14, 0.12, 0.95),
		Color(0.54, 0.04, 0.08, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	proc.color_ramp = gtex
	gpu.process_material = proc

	var qm := QuadMesh.new()
	qm.size = Vector2(0.26, 0.38)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = get_star_particle_texture()
	mat.albedo_color = Color(1.0, 0.24, 0.14, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.18, 0.10)
	mat.emission_energy_multiplier = 2.1
	qm.material = mat
	gpu.draw_pass_1 = qm
	return gpu


static var _alpha_eye_tex_cache: ImageTexture = null


static func get_alpha_crimson_eye_texture() -> ImageTexture:
	## Crisp 12x6 pixel-art twin glowing crimson Alpha eye gleam (TEXTURE_FILTER_NEAREST).
	if _alpha_eye_tex_cache != null:
		return _alpha_eye_tex_cache
	var img := Image.create(12, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var glow := Color(0.95, 0.12, 0.14, 0.58)
	var mid := Color(1.0, 0.24, 0.20, 0.96)
	var core := Color(1.0, 0.92, 0.82, 1.0)
	for ex in [2, 9]:
		var ex_i: int = int(ex)
		for ox in range(-2, 3):
			for oy in range(-1, 2):
				var px: int = ex_i + ox
				var py: int = 3 + oy
				if px < 0 or px >= 12 or py < 0 or py >= 6:
					continue
				if ox == 0 and oy == 0:
					img.set_pixel(px, py, core)
				elif absi(ox) <= 1 and oy == 0:
					img.set_pixel(px, py, mid)
				elif absi(ox) + absi(oy) <= 2:
					img.set_pixel(px, py, glow)
	_alpha_eye_tex_cache = ImageTexture.create_from_image(img)
	return _alpha_eye_tex_cache


static func make_alpha_crimson_eyes_3d(pixel_size_m: float = 0.036) -> Sprite3D:
	## Glowing crimson Alpha eyes billboard sprite layered crisply over the Alpha's head area.
	var sp := Sprite3D.new()
	sp.name = "AlphaCrimsonEyes3D"
	sp.texture = get_alpha_crimson_eye_texture()
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.no_depth_test = false
	sp.render_priority = 14
	sp.pixel_size = pixel_size_m
	sp.modulate = Color(1.25, 0.92, 0.92, 0.96)
	return sp


static func compute_potential_stars(enc: Dictionary) -> int:
	## Computes Paleodex Radar potential stars (1-3) from IV quality.
	var ivs: Dictionary = enc.get("ivs", {}) as Dictionary
	if ivs.is_empty():
		return 1
	var max_cnt := 0
	var total := 0
	var stat_cnt := 0
	for k in ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
		var v := int(ivs.get(k, 15))
		total += v
		stat_cnt += 1
		if v >= 31:
			max_cnt += 1
	var avg := float(total) / float(maxi(1, stat_cnt))
	if max_cnt >= 3 or avg >= 25.5:
		return 3
	if max_cnt >= 2 or avg >= 20.0:
		return 2
	return 1
