class_name FusionSpriteBuilder
extends RefCounted

## Multi-Variant Infinite Fusion 2 Sprite Builder (res://systems/fusion_sprite_builder.gd).
## Supports Original×Original, Original×Ported, and Ported×Ported pairs in both Forward (A+B)
## and Reversed (B+A) orientations across selectable "badass" (Apex) & "reference" (Easter-Egg)
## style slots plus unlimited numbered alts.
##
## Resolution Priority (Zero-N^2 Bottleneck via bounded LRU cache, max_cached_textures = 128):
##   1. Checks res://assets/ported_dex/fusion_manifest.json + convention filenames via PortedDexLoader:
##      - "badass":    <head>.<body>_badass.png -> <head>.<body>.png -> numbered alts
##      - "reference": <head>.<body>_ref.png -> <head>.<body>_ref2.png -> numbered alts
##   2. If no custom PNG exists for the requested variant, falls back to crisp pixel-art
##      ShaderMaterial synthesis (strictly enforcing CanvasItem.TEXTURE_FILTER_NEAREST):
##      - "badass" Fallback:    Head palette composite + boosted contrast + obsidian outline +
##                              glowing Primal/Amber apex rim-light aura.
##      - "reference" Fallback: High-contrast cyber-mecha / kaiju-chrome retro palette-swap +
##                              holographic scanline sheen.

const VARIANT_BADASS: String = "badass"
const VARIANT_REFERENCE: String = "reference"
const VALID_VARIANTS: Array[String] = [VARIANT_BADASS, VARIANT_REFERENCE]

const BADASS_FALLBACK_SHADER_CODE: String = """
shader_type canvas_item;

uniform vec4 head_primary : source_color = vec4(1.0, 0.50, 0.18, 1.0);
uniform vec4 head_secondary : source_color = vec4(0.24, 0.90, 1.0, 1.0);
uniform vec4 apex_aura_color : source_color = vec4(1.0, 0.72, 0.22, 1.0);
uniform float swap_strength : hint_range(0.0, 1.0) = 0.62;
uniform float shiny_boost : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	float neighbor_a = max(
		max(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
		max(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
	);

	// Subtle glowing Primal/Amber apex rim halo immediately outside opaque pixels
	if (tex.a < 0.05) {
		if (neighbor_a > 0.35) {
			float pulse = 0.65 + 0.35 * sin(TIME * 4.5 + UV.y * 12.0);
			COLOR = vec4(apex_aura_color.rgb, 0.42 * pulse);
		} else {
			discard;
		}
	} else {
		// Crisp dark obsidian outline along silhouette boundary pixels
		float min_neighbor_a = min(
			min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		float is_edge = 1.0 - step(0.25, min_neighbor_a);

		float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		float contrasted = clamp((lum - 0.5) * 1.24 + 0.5, 0.0, 1.0);
		vec3 mapped = mix(head_secondary.rgb * 0.52, head_primary.rgb, smoothstep(0.16, 0.86, contrasted));
		vec3 fused = mix(tex.rgb, mapped * (0.50 + contrasted * 0.92), swap_strength);

		// Dark obsidian border + warm amber rim accent on upper silhouette edge
		vec3 rim_col = mix(vec3(0.06, 0.05, 0.09), apex_aura_color.rgb * 0.85, (1.0 - UV.y) * 0.35);
		fused = mix(fused, rim_col, is_edge * 0.72);

		if (shiny_boost > 0.01) {
			fused = mix(fused, vec3(1.0, 0.92, 0.52) * (0.65 + contrasted * 0.55), shiny_boost * 0.38);
		}
		COLOR = vec4(clamp(fused, 0.0, 1.0), tex.a);
	}
}
"""

const REFERENCE_FALLBACK_SHADER_CODE: String = """
shader_type canvas_item;

uniform vec4 head_primary : source_color = vec4(0.24, 0.94, 1.0, 1.0);
uniform vec4 head_secondary : source_color = vec4(0.96, 0.32, 0.78, 1.0);
uniform float shiny_boost : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	// Retro / Cyber-Mecha / Kaiju-Chrome 4-band quantized metallic palette swap
	float band = floor(lum * 4.0) / 3.0;
	vec3 chrome_dark = vec3(0.08, 0.10, 0.18);
	vec3 chrome_mid = mix(head_secondary.rgb, vec3(0.76, 0.84, 0.96), 0.45);
	vec3 chrome_hi = mix(head_primary.rgb, vec3(0.95, 0.98, 1.0), 0.35);
	vec3 cyber = mix(chrome_dark, chrome_mid, smoothstep(0.10, 0.55, band));
	cyber = mix(cyber, chrome_hi, smoothstep(0.55, 0.95, band));

	// Holographic scanline sheen
	float scan = 0.90 + 0.10 * sin(UV.y * 150.0 + TIME * 6.0);
	float sheen = smoothstep(0.82, 0.98, sin((UV.x + UV.y) * 9.0 - TIME * 2.8)) * 0.24;
	vec3 out_rgb = cyber * scan + vec3(0.32, 0.96, 1.0) * sheen;

	if (shiny_boost > 0.01) {
		out_rgb = mix(out_rgb, vec3(1.0, 0.88, 0.36) * (0.72 + band * 0.45), shiny_boost * 0.36);
	}
	COLOR = vec4(clamp(out_rgb, 0.0, 1.0), tex.a);
}
"""

const TRICORE_FALLBACK_SHADER_CODE: String = """
shader_type canvas_item;

uniform vec4 core_color_a : source_color = vec4(1.0, 0.48, 0.18, 1.0);
uniform vec4 core_color_b : source_color = vec4(0.18, 0.92, 1.0, 1.0);
uniform vec4 core_color_c : source_color = vec4(0.32, 0.96, 0.50, 1.0);
uniform vec4 ring_gold : source_color = vec4(1.0, 0.84, 0.24, 1.0);
uniform vec4 ring_cyan : source_color = vec4(0.14, 0.96, 1.0, 1.0);
uniform float unstable_mode : hint_range(0.0, 1.0) = 0.0;
uniform float shiny_boost : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 centered = UV - vec2(0.5, 0.52);
	float dist = length(centered);
	float ang = atan(centered.y, centered.x);

	// Pulsing gold-and-cyan triple-ring aura (or unstable crimson-amber destabilization aura)
	vec3 aura_primary = mix(ring_gold.rgb, vec3(1.0, 0.22, 0.20), unstable_mode);
	vec3 aura_secondary = mix(ring_cyan.rgb, vec3(1.0, 0.68, 0.14), unstable_mode);
	float r1 = smoothstep(0.022, 0.0, abs(dist - (0.31 + 0.015 * sin(TIME * 4.5 + ang * 3.0))));
	float r2 = smoothstep(0.020, 0.0, abs(dist - (0.38 + 0.015 * cos(TIME * 3.8 - ang * 3.0))));
	float r3 = smoothstep(0.018, 0.0, abs(dist - (0.45 + 0.012 * sin(TIME * 5.2 + ang * 6.0))));
	float ring_alpha = clamp(r1 * 0.65 + r2 * 0.55 + r3 * 0.45, 0.0, 0.85);
	vec3 ring_col = mix(aura_primary, aura_secondary, clamp(r2 + r3 * 0.5, 0.0, 1.0));

	if (tex.a < 0.05) {
		float neighbor_a = max(
			max(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			max(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		if (neighbor_a > 0.35) {
			float rim_pulse = 0.68 + 0.32 * sin(TIME * 6.0 + UV.y * 14.0);
			COLOR = vec4(mix(aura_primary, aura_secondary, 0.5 + 0.5 * sin(TIME * 3.0 + UV.x * 8.0)), 0.62 * rim_pulse);
		} else if (ring_alpha > 0.08) {
			float pulse = 0.72 + 0.28 * sin(TIME * 5.0 + dist * 18.0);
			COLOR = vec4(ring_col, ring_alpha * 0.58 * pulse);
		} else {
			discard;
		}
	} else {
		float min_neighbor_a = min(
			min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		float is_edge = 1.0 - step(0.25, min_neighbor_a);
		float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		float contrasted = clamp((lum - 0.5) * 1.28 + 0.5, 0.0, 1.0);

		// Tri-band chromatic synthesis across all 3 parent species
		vec3 tri_col = mix(core_color_b.rgb, core_color_a.rgb, smoothstep(0.15, 0.55, UV.x + (1.0 - UV.y) * 0.25));
		tri_col = mix(tri_col, core_color_c.rgb, smoothstep(0.45, 0.88, UV.y));
		vec3 fused = mix(tex.rgb, tri_col * (0.48 + contrasted * 0.96), 0.58);

		// Subtle energy vein shimmer + dark obsidian pixel outline
		float shimmer = smoothstep(0.84, 0.98, sin((UV.x * 2.0 - UV.y) * 10.0 - TIME * 4.2)) * 0.28;
		fused += mix(aura_primary, aura_secondary, 0.5) * shimmer;
		vec3 rim_col = mix(vec3(0.06, 0.05, 0.10), aura_primary, 0.45);
		fused = mix(fused, rim_col, is_edge * 0.76);

		if (shiny_boost > 0.01) {
			fused = mix(fused, vec3(1.0, 0.94, 0.58) * (0.68 + contrasted * 0.52), shiny_boost * 0.40);
		}
		COLOR = vec4(clamp(fused, 0.0, 1.0), tex.a);
	}
}
"""

const CUSTOM_FUSIONS_DIR: String = "res://assets/sprites/fusions"
const IMPORTED_FUSIONS_DIR: String = "res://assets/sprites/fusions/imported"
const THEMES_JSON_PATH: String = "res://data/fusion_sprite_themes.json"
const MAX_COMPOSITE_CACHE: int = 128

static var _cached_themes_data: Dictionary = {}
static var _themes_loaded: bool = false

## Curated 4-stop elemental color ramps: [deep_shadow, mid_scale, bright_hi, accent_glow]
const ELEMENT_COLOR_RAMPS: Dictionary = {
	"fire":     [Color("#241418"), Color("#B83A22"), Color("#F27830"), Color("#FFD048")],
	"water":    [Color("#0C243A"), Color("#186486"), Color("#3CC0D4"), Color("#9CF4FF")],
	"grass":    [Color("#142C1A"), Color("#2E7D3C"), Color("#68C050"), Color("#D8E868")],
	"electric": [Color("#241E14"), Color("#B88C1C"), Color("#F4D23C"), Color("#78F0FF")],
	"rock":     [Color("#261E18"), Color("#786246"), Color("#B69C72"), Color("#F2C464")],
	"ground":   [Color("#2B1C14"), Color("#8E5D36"), Color("#CE985A"), Color("#F4D084")],
	"ice":      [Color("#142840"), Color("#3C88B8"), Color("#86DCF4"), Color("#E6FAFF")],
	"dragon":   [Color("#1A1634"), Color("#4C3C9C"), Color("#8870E0"), Color("#FFC44C")],
	"dark":     [Color("#14121C"), Color("#3A3248"), Color("#685A78"), Color("#D4587A")],
	"steel":    [Color("#1C222C"), Color("#5E6C80"), Color("#A2B2C6"), Color("#7AE4FF")],
	"bug":      [Color("#1C2812"), Color("#668A24"), Color("#A8CC3E"), Color("#FFB838")],
	"poison":   [Color("#22142C"), Color("#72348E"), Color("#B262C8"), Color("#6CF0A4")],
	"psychic":  [Color("#2C1428"), Color("#A8387A"), Color("#EC78B4"), Color("#FFE088")],
	"flying":   [Color("#1C243C"), Color("#5678B8"), Color("#9CC0F4"), Color("#F6E8C4")],
	"fighting": [Color("#2C1614"), Color("#983228"), Color("#DC6248"), Color("#F8C864")],
	"ghost":    [Color("#18122A"), Color("#543A84"), Color("#9274C8"), Color("#68F4DC")],
	"fairy":    [Color("#2C1828"), Color("#B8588E"), Color("#F49EC8"), Color("#FFF0A6")],
	"normal":   [Color("#282420"), Color("#847C6E"), Color("#C4BCA8"), Color("#F2E4B8")],
}

## Species-specific signature palette ramps (e.g. Pyrodon obsidian/molten-amber, Tidalyx ocean-teal/aqua)
const SPECIES_PALETTE_RAMPS: Dictionary = {
	"pyrodon":     [Color("#1E181C"), Color("#44363C"), Color("#7A6466"), Color("#FF6A1E")],
	"kindlony":    [Color("#2E1412"), Color("#C63E22"), Color("#F47A2E"), Color("#FFD24A")],
	"tidalyx":     [Color("#0B2638"), Color("#16627A"), Color("#34B4C6"), Color("#9AF6FF")],
	"finnyx":      [Color("#0D2842"), Color("#1C72A4"), Color("#4CC8E4"), Color("#A8F8FF")],
	"cycylo":      [Color("#162E18"), Color("#36843E"), Color("#76C856"), Color("#F0D058")],
	"verdalo":     [Color("#122A16"), Color("#2A7236"), Color("#66B84C"), Color("#E6C44C")],
	"tricerock":   [Color("#221E1C"), Color("#6A5E54"), Color("#A89882"), Color("#FFB642")],
	"spinosurge":  [Color("#0E2036"), Color("#245C9A"), Color("#4EA2E4"), Color("#FF743C")],
	"gildodon":    [Color("#2C1E10"), Color("#B48428"), Color("#F0C84C"), Color("#FFF4A8")],
	"amberglow":   [Color("#261A0E"), Color("#B86E1C"), Color("#FFA828"), Color("#FFF284")],
	"ashenmaw":    [Color("#1C1420"), Color("#5A3454"), Color("#A85862"), Color("#FF7C32")],
	"monsoodon":   [Color("#0E1E36"), Color("#285A8E"), Color("#56A6D8"), Color("#90F4E8")],
	"fulgurops":   [Color("#1C202E"), Color("#4E5C7C"), Color("#92A6C4"), Color("#FFE048")],
}

## Species-aware head crop rect (in 96x96 coords) & body head-attach anchor so swimmers like Tidalyx
## composite their coral-crested jaws cleanly instead of their upper-left tail fin!
const SPECIES_HEAD_ANCHORS: Dictionary = {
	"pyrodon":    { "head_rect": Rect2i(6, 8, 38, 38),  "attach": Vector2i(26, 25), "erase_r": Vector2i(18, 17), "scale": 1.00 },
	"tidalyx":    { "head_rect": Rect2i(3, 46, 42, 42), "attach": Vector2i(22, 66), "erase_r": Vector2i(19, 17), "scale": 0.96 },
	"kindlony":   { "head_rect": Rect2i(8, 32, 36, 32), "attach": Vector2i(26, 46), "erase_r": Vector2i(15, 14), "scale": 0.96 },
	"finnyx":     { "head_rect": Rect2i(8, 22, 38, 34), "attach": Vector2i(27, 40), "erase_r": Vector2i(16, 15), "scale": 0.96 },
	"cycylo":     { "head_rect": Rect2i(12, 22, 38, 36), "attach": Vector2i(30, 40), "erase_r": Vector2i(16, 15), "scale": 0.96 },
	"verdalo":    { "head_rect": Rect2i(4, 14, 40, 38), "attach": Vector2i(24, 34), "erase_r": Vector2i(17, 16), "scale": 0.98 },
	"velorix":    { "head_rect": Rect2i(8, 32, 38, 32), "attach": Vector2i(26, 46), "erase_r": Vector2i(15, 14), "scale": 0.95 },
	"tricerock":  { "head_rect": Rect2i(3, 26, 44, 40), "attach": Vector2i(24, 46), "erase_r": Vector2i(18, 17), "scale": 0.96 },
	"spinosurge": { "head_rect": Rect2i(3, 18, 40, 36), "attach": Vector2i(22, 36), "erase_r": Vector2i(17, 15), "scale": 0.96 },
	"gildodon":   { "head_rect": Rect2i(3, 24, 42, 38), "attach": Vector2i(24, 44), "erase_r": Vector2i(17, 16), "scale": 0.96 },
	# 12 Elemental Regi Titans — centered monolith Braille-face anchor so procedural fusions replace the central head cleanly!
	"regipyre":   { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regitide":   { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regiflora":  { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regibrawl":  { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regivenom":  { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regiterra":  { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regigale":   { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regipsyche": { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regichitin": { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regiwraith": { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regiumbra":  { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	"regifae":    { "head_rect": Rect2i(26, 12, 44, 38), "attach": Vector2i(48, 30), "erase_r": Vector2i(21, 18), "scale": 0.94 },
	# Prehistoric Ambree + all 18 Dinosaur Evolutions — pixel-measured 96x96 head & neck anchors (including quadrupeds & winged flyers!)
	"ambree":      { "head_rect": Rect2i(6, 24, 34, 30),  "attach": Vector2i(23, 39), "erase_r": Vector2i(15, 13), "scale": 0.96 },
	"pyrobreon":   { "head_rect": Rect2i(6, 14, 38, 30),  "attach": Vector2i(25, 29), "erase_r": Vector2i(17, 13), "scale": 0.98 },
	"maribreon":   { "head_rect": Rect2i(6, 20, 38, 28),  "attach": Vector2i(25, 34), "erase_r": Vector2i(17, 12), "scale": 0.96 },
	"voltabreon":  { "head_rect": Rect2i(8, 12, 44, 38),  "attach": Vector2i(30, 31), "erase_r": Vector2i(18, 16), "scale": 0.94 },
	"florabreon":  { "head_rect": Rect2i(6, 12, 42, 34),  "attach": Vector2i(25, 30), "erase_r": Vector2i(16, 14), "scale": 0.96 },
	"cryobreon":   { "head_rect": Rect2i(6, 10, 38, 36),  "attach": Vector2i(24, 28), "erase_r": Vector2i(17, 15), "scale": 0.96 },
	"brawbreon":   { "head_rect": Rect2i(14, 10, 38, 32), "attach": Vector2i(33, 26), "erase_r": Vector2i(17, 14), "scale": 0.96 },
	"venobreon":   { "head_rect": Rect2i(8, 10, 42, 34),  "attach": Vector2i(27, 26), "erase_r": Vector2i(18, 15), "scale": 0.96 },
	"terrabreon":  { "head_rect": Rect2i(8, 13, 44, 50),  "attach": Vector2i(35, 42), "erase_r": Vector2i(26, 31), "scale": 0.96 },
	"aerobreon":   { "head_rect": Rect2i(24, 16, 30, 30), "attach": Vector2i(39, 31), "erase_r": Vector2i(13, 13), "scale": 1.06 },
	"psibreon":    { "head_rect": Rect2i(12, 10, 32, 34), "attach": Vector2i(28, 27), "erase_r": Vector2i(14, 15), "scale": 0.96 },
	"chitinbreon": { "head_rect": Rect2i(10, 14, 34, 32), "attach": Vector2i(27, 30), "erase_r": Vector2i(15, 14), "scale": 0.96 },
	"lithobreon":  { "head_rect": Rect2i(6, 40, 34, 32),  "attach": Vector2i(23, 56), "erase_r": Vector2i(15, 14), "scale": 0.94 },
	"spectbreon":  { "head_rect": Rect2i(6, 14, 38, 32),  "attach": Vector2i(24, 30), "erase_r": Vector2i(16, 14), "scale": 0.96 },
	"dracobreon":  { "head_rect": Rect2i(10, 14, 38, 32), "attach": Vector2i(28, 30), "erase_r": Vector2i(17, 14), "scale": 0.96 },
	"umbrabreon":  { "head_rect": Rect2i(6, 12, 36, 34),  "attach": Vector2i(24, 29), "erase_r": Vector2i(16, 15), "scale": 0.96 },
	"ferrobreon":  { "head_rect": Rect2i(6, 14, 38, 32),  "attach": Vector2i(25, 30), "erase_r": Vector2i(17, 14), "scale": 0.96 },
	"sylphbreon":  { "head_rect": Rect2i(24, 12, 30, 30), "attach": Vector2i(39, 27), "erase_r": Vector2i(13, 13), "scale": 1.08 },
	"primebreon":  { "head_rect": Rect2i(6, 12, 38, 32),  "attach": Vector2i(25, 28), "erase_r": Vector2i(17, 14), "scale": 0.98 },
}

static var _composite_lru: Dictionary = {} # key -> ImageTexture
static var _composite_lru_order: Array[String] = []
static var _badass_shader: Shader = null
static var _reference_shader: Shader = null
static var _tricore_shader: Shader = null


static func _get_game_state() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("GameState")
	return null


static func _get_badass_shader() -> Shader:
	if _badass_shader == null:
		_badass_shader = Shader.new()
		_badass_shader.code = BADASS_FALLBACK_SHADER_CODE
	return _badass_shader


static func _get_reference_shader() -> Shader:
	if _reference_shader == null:
		_reference_shader = Shader.new()
		_reference_shader.code = REFERENCE_FALLBACK_SHADER_CODE
	return _reference_shader


static func _get_tricore_shader() -> Shader:
	if _tricore_shader == null:
		_tricore_shader = Shader.new()
		_tricore_shader.code = TRICORE_FALLBACK_SHADER_CODE
	return _tricore_shader


static func normalize_variant(variant: String) -> String:
	var v := variant.strip_edges().to_lower()
	return VARIANT_REFERENCE if (v == VARIANT_REFERENCE or v == "ref") else VARIANT_BADASS


static func _ensure_themes_loaded() -> void:
	if _themes_loaded:
		return
	_themes_loaded = true
	if FileAccess.file_exists(THEMES_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(THEMES_JSON_PATH))
		if parsed is Dictionary:
			_cached_themes_data = parsed as Dictionary


static func get_reference_theme_info(head_ref: Variant, body_ref: Variant) -> Dictionary:
	_ensure_themes_loaded()
	var h_slug := _normalize_species_slug(head_ref)
	var b_slug := _normalize_species_slug(body_ref)
	var pair_key := "%s_%s" % [h_slug, b_slug]
	var archetypes: Dictionary = _cached_themes_data.get("reference_archetypes", {}) as Dictionary
	var overrides: Dictionary = _cached_themes_data.get("pair_overrides", {}) as Dictionary
	var theme_key := str(overrides.get(pair_key, ""))
	if theme_key.is_empty() or not archetypes.has(theme_key):
		var keys: Array = archetypes.keys()
		keys.sort()
		if not keys.is_empty():
			theme_key = str(keys[abs(pair_key.hash()) % keys.size()])
	if archetypes.has(theme_key):
		var info := (archetypes[theme_key] as Dictionary).duplicate(true)
		info["theme_key"] = theme_key
		return info
	return {
		"theme_key": "kaiju_atomic",
		"label": "ATOMIC KAIJU",
		"tag": "KAIJU",
		"ramp": ["#121722", "#2D384C", "#5B6E8A", "#46F2FF"],
		"glow": "#78F8FF",
	}


static func build_reversed_pair(head_ref: Variant, body_ref: Variant) -> Dictionary:
	return {
		"head_id": body_ref,
		"body_id": head_ref,
	}


static func get_available_variants(head_ref: Variant, body_ref: Variant) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	var pair_k := "%s.%s" % [_normalize_species_slug(head_ref), _normalize_species_slug(body_ref)]
	var badass_paths: Array[String] = []
	if SpriteRegistry.has_manifest_entry(pair_k):
		var if_total := SpriteRegistry.get_alt_count(pair_k)
		for ai in range(if_total):
			var mp := SpriteRegistry.get_battle_sprite_path(pair_k, ai, false)
			if not mp.is_empty() and not badass_paths.has(mp):
				badass_paths.append(mp)
	var direct_badass := _resolve_direct_custom_fusion_path(head_ref, body_ref, VARIANT_BADASS)
	for bp in PortedDexLoader.resolve_fusion_variant_paths(head_ref, body_ref, VARIANT_BADASS):
		if not badass_paths.has(bp):
			badass_paths.append(bp)
	if not direct_badass.is_empty() and not badass_paths.has(direct_badass):
		badass_paths.insert(0, direct_badass)
	if badass_paths.is_empty():
		slots.append({
			"variant": VARIANT_BADASS,
			"index": 0,
			"is_custom": false,
			"path": "procedural_badass_shader",
			"label": "BADASS (APEX COMPOSITE)",
		})
	else:
		for i in range(badass_paths.size()):
			slots.append({
				"variant": VARIANT_BADASS,
				"index": i,
				"is_custom": true,
				"path": badass_paths[i],
				"label": "BADASS #%d" % (i + 1) if badass_paths.size() > 1 else "BADASS (CUSTOM)",
			})

	var direct_ref := _resolve_direct_custom_fusion_path(head_ref, body_ref, VARIANT_REFERENCE)
	var ref_paths := PortedDexLoader.resolve_fusion_variant_paths(head_ref, body_ref, VARIANT_REFERENCE)
	if not direct_ref.is_empty() and not ref_paths.has(direct_ref):
		ref_paths.insert(0, direct_ref)
	if ref_paths.is_empty():
		var ref_theme := get_reference_theme_info(head_ref, body_ref)
		slots.append({
			"variant": VARIANT_REFERENCE,
			"index": 0,
			"is_custom": false,
			"path": "procedural_reference_shader",
			"label": "REF (%s)" % str(ref_theme.get("label", "KAIJU")),
		})
	else:
		for i in range(ref_paths.size()):
			slots.append({
				"variant": VARIANT_REFERENCE,
				"index": i,
				"is_custom": true,
				"path": ref_paths[i],
				"label": "REFERENCE #%d" % (i + 1) if ref_paths.size() > 1 else "REFERENCE (CUSTOM)",
			})

	return slots


static func cycle_fusion_variant(mon: Dictionary) -> Dictionary:
	var h_id := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
	var b_id := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
	var slots := get_available_variants(h_id, b_id)
	if slots.is_empty():
		return { "variant": VARIANT_BADASS, "index": 0, "label": "BADASS", "is_custom": false }

	var cur_var := normalize_variant(str(mon.get("fusion_sprite_variant", VARIANT_BADASS)))
	var cur_idx := maxi(0, int(mon.get("fusion_sprite_index", 0)))
	var found_pos: int = -1
	for i in range(slots.size()):
		if str(slots[i]["variant"]) == cur_var and int(slots[i]["index"]) == cur_idx:
			found_pos = i
			break

	var next_slot: Dictionary = slots[(found_pos + 1) % slots.size()]
	mon["fusion_sprite_variant"] = str(next_slot["variant"])
	mon["fusion_sprite_index"] = int(next_slot["index"])
	mon["sprite_alt_index"] = int(next_slot["index"])
	return next_slot.duplicate(true)


static func build_fusion_visual(
	head_ref: Variant,
	body_ref: Variant,
	is_shiny: bool = false,
	alt_suffix: String = "",
	variant: String = VARIANT_BADASS,
	variant_index: int = 0
) -> Dictionary:
	var clean_var := normalize_variant(variant)
	var clean_idx := maxi(0, variant_index)
	var head_col: Color = _resolve_species_primary_color(head_ref)
	var body_col: Color = _resolve_species_primary_color(body_ref)
	var head_sec: Color = _resolve_species_secondary_color(head_ref, body_col)

	# 0. Priority 0: Universal Infinite Fusion Sprite Manifest (res://data/if_sprite_manifest.json via SpriteRegistry)
	var pair_key := "%s.%s" % [_normalize_species_slug(head_ref), _normalize_species_slug(body_ref)]
	if clean_var == VARIANT_BADASS and SpriteRegistry.has_manifest_entry(pair_key):
		var total_alts := maxi(1, SpriteRegistry.get_alt_count(pair_key))
		var norm_alt := posmod(clean_idx, total_alts)
		var if_tex: Texture2D = SpriteRegistry.get_battle_sprite(pair_key, norm_alt, is_shiny)
		if if_tex != null:
			var ded_sh := is_shiny and SpriteRegistry.has_dedicated_shiny_sprite(pair_key, norm_alt)
			var sh_mat: ShaderMaterial = ShinyVisuals.make_shiny_material_2d(pair_key) if (is_shiny and not ded_sh) else null
			return {
				"texture": if_tex,
				"material": sh_mat,
				"is_custom_sprite": true,
				"uses_dedicated_shiny": ded_sh,
				"from_if_manifest": true,
				"is_procedural_composite": false,
				"source_path": SpriteRegistry.get_battle_sprite_path(pair_key, norm_alt, is_shiny),
				"variant": clean_var,
				"variant_index": norm_alt,
				"head_color": head_col,
				"body_color": body_col,
				"available_count": total_alts,
			}

	# 1. Priority 1: Check custom fusion PNG in res://assets/sprites/fusions/{head_id}_{body_id}.png first,
	#    then {head_id}.{body_id}.png, then PortedDexLoader manifest + bounded LRU cache!
	var custom_path: String = _resolve_direct_custom_fusion_path(head_ref, body_ref, clean_var)
	if custom_path.is_empty():
		custom_path = PortedDexLoader.resolve_fusion_sprite_path(
			head_ref, body_ref, alt_suffix, clean_var, clean_idx
		)
	if not custom_path.is_empty():
		var custom_tex: Texture2D = PortedDexLoader.get_texture_cached(custom_path)
		if custom_tex == null and ResourceLoader.exists(custom_path):
			custom_tex = load(custom_path) as Texture2D
		if custom_tex != null:
			return {
				"texture": custom_tex,
				"material": null,
				"is_custom_sprite": true,
				"is_procedural_composite": false,
				"source_path": custom_path,
				"variant": clean_var,
				"variant_index": clean_idx,
				"head_color": head_col,
				"body_color": body_col,
				"available_count": get_available_variants(head_ref, body_ref).size(),
			}

	# 2. Priority 2: True Procedural Head+Body Pixel Composite (Head elemental palette remapped onto Body
	#    + Head's head/crest composited onto Body's head anchor with crisp dark outlines, LRU-cached!)
	return _build_procedural_fusion_visual(head_ref, body_ref, is_shiny, clean_var)


static func apply_fusion_visual(
	target_node: CanvasItem,
	head_ref: Variant,
	body_ref: Variant,
	is_shiny: bool = false,
	alt_suffix: String = "",
	variant: String = VARIANT_BADASS,
	variant_index: int = 0
) -> Dictionary:
	var vis := build_fusion_visual(head_ref, body_ref, is_shiny, alt_suffix, variant, variant_index)
	if target_node == null:
		return vis

	target_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex: Texture2D = vis.get("texture") as Texture2D
	if target_node is Sprite2D:
		(target_node as Sprite2D).texture = tex
	elif target_node is TextureRect:
		(target_node as TextureRect).texture = tex

	target_node.material = vis.get("material") as ShaderMaterial
	if bool(vis.get("is_custom_sprite", false)) and is_shiny:
		if target_node.material == null and not bool(vis.get("uses_dedicated_shiny", false)):
			var sh_key := "%s.%s" % [_normalize_species_slug(head_ref), _normalize_species_slug(body_ref)]
			var sh_mat := ShinyVisuals.make_shiny_material_2d(sh_key)
			if sh_mat != null:
				target_node.material = sh_mat
				target_node.modulate = Color.WHITE
			else:
				target_node.modulate = Color(1.16, 1.08, 0.72, 1.0)
		else:
			target_node.modulate = Color.WHITE
	else:
		target_node.modulate = Color.WHITE
	return vis


static func build_triple_fusion_visual(
	species_refs: Array,
	is_shiny: bool = false,
	variant_index: int = 0,
	unstable: bool = false
) -> Dictionary:
	PortedDexLoader.ensure_loaded()
	PortedDexLoader.ensure_manifest_loaded()
	var clean_idx := maxi(0, variant_index)
	var col_a: Color = _resolve_species_primary_color(species_refs[0]) if species_refs.size() > 0 else Color(1.0, 0.50, 0.18)
	var col_b: Color = _resolve_species_primary_color(species_refs[1]) if species_refs.size() > 1 else Color(0.18, 0.92, 1.0)
	var col_c: Color = _resolve_species_primary_color(species_refs[2]) if species_refs.size() > 2 else Color(0.32, 0.96, 0.50)

	# 0a. Priority 0a: Universal Infinite Fusion Sprite Manifest (res://data/if_sprite_manifest.json via SpriteRegistry)
	var canon_tri := TriCoreRegistry.resolve_triple_fusion_id(species_refs)
	if not unstable and not canon_tri.is_empty() and SpriteRegistry.has_manifest_entry(canon_tri):
		var sr_tex: Texture2D = SpriteRegistry.get_battle_sprite(canon_tri, clean_idx, is_shiny)
		if sr_tex != null:
			var sr_ded_sh := is_shiny and SpriteRegistry.has_dedicated_shiny_sprite(canon_tri, clean_idx)
			var sr_mat: ShaderMaterial = ShinyVisuals.make_shiny_material_2d(canon_tri) if (is_shiny and not sr_ded_sh) else null
			var sr_alts := maxi(1, SpriteRegistry.get_alt_count(canon_tri))
			return {
				"texture": sr_tex,
				"material": sr_mat,
				"is_custom_sprite": true,
				"uses_dedicated_shiny": sr_ded_sh,
				"from_if_manifest": true,
				"is_triple": true,
				"triple_species_id": canon_tri,
				"source_path": SpriteRegistry.get_battle_sprite_path(canon_tri, clean_idx, is_shiny),
				"variant": VARIANT_BADASS,
				"variant_index": posmod(clean_idx, sr_alts),
				"sprite_key": "if_alt:%d" % posmod(clean_idx, sr_alts),
				"available_count": maxi(2, sr_alts),
			}

	# 0. Priority 0: Official normalized Infinite Fusion Triple Fusion PNG in res://data/triple_fusions.json!
	var if_entry := TriCoreRegistry.find_if_triple_entry_for_parents(species_refs)
	if not unstable and clean_idx == 0 and not if_entry.is_empty():
		var if_sp_id := str(if_entry.get("species_id", "")).strip_edges().to_lower()
		var shiny_p := str(if_entry.get("shiny_sprite_path", "")).strip_edges()
		var has_ded_shiny := is_shiny and not shiny_p.is_empty() and (ResourceLoader.exists(shiny_p) or FileAccess.file_exists(shiny_p))
		var chosen_if_path := shiny_p if has_ded_shiny else str(if_entry.get("sprite_path", "")).strip_edges()
		var if_tex: Texture2D = null
		if not chosen_if_path.is_empty():
			if ResourceLoader.exists(chosen_if_path):
				if_tex = ResourceLoader.load(chosen_if_path) as Texture2D
			elif FileAccess.file_exists(chosen_if_path):
				if_tex = PortedDexLoader.get_texture_cached(chosen_if_path)
		if if_tex != null:
			var sh_mat: ShaderMaterial = null
			if is_shiny and not has_ded_shiny:
				sh_mat = ShinyVisuals.make_shiny_material_2d(if_sp_id)
			var extra_paths := PortedDexLoader.resolve_triple_sprite_paths(species_refs)
			return {
				"texture": if_tex,
				"material": sh_mat,
				"is_custom_sprite": true,
				"uses_dedicated_shiny": has_ded_shiny,
				"is_triple": true,
				"triple_species_id": if_sp_id,
				"source_path": chosen_if_path,
				"artist": str(if_entry.get("artist", "")),
				"variant": VARIANT_BADASS,
				"variant_index": 0,
				"sprite_key": "if_triple:%s" % if_sp_id,
				"available_count": maxi(2, extra_paths.size() + 1),
			}

	# 1. Check custom Triple Fusion PNG via Manifest + bounded LRU cache (unless unstable boss aura requested)
	var custom_paths := PortedDexLoader.resolve_triple_sprite_paths(species_refs)
	if not unstable and not custom_paths.is_empty():
		var chosen_path := custom_paths[clampi(clean_idx, 0, custom_paths.size() - 1)]
		var custom_tex := PortedDexLoader.get_texture_cached(chosen_path)
		if custom_tex != null:
			var sh_mat_m: ShaderMaterial = null
			if is_shiny:
				var fallback_key := str(if_entry.get("species_id", "")) if not if_entry.is_empty() else (str(species_refs[0]) if not species_refs.is_empty() else "triple")
				sh_mat_m = ShinyVisuals.make_shiny_material_2d(fallback_key)
			return {
				"texture": custom_tex,
				"material": sh_mat_m,
				"is_custom_sprite": true,
				"is_triple": true,
				"source_path": chosen_path,
				"variant": VARIANT_BADASS,
				"variant_index": clampi(clean_idx, 0, custom_paths.size() - 1),
				"sprite_key": "triple:%d" % clampi(clean_idx, 0, custom_paths.size() - 1),
				"available_count": custom_paths.size() + 1,
			}

	# 2. Procedural Tri-Core Composite with pulsing Gold-and-Cyan triple-ring aura shader
	var base_tex: Texture2D = null
	for ref in species_refs:
		base_tex = _resolve_base_texture(ref)
		if base_tex != null:
			break

	var mat := ShaderMaterial.new()
	mat.shader = _get_tricore_shader()
	mat.set_shader_parameter("core_color_a", col_a)
	mat.set_shader_parameter("core_color_b", col_b)
	mat.set_shader_parameter("core_color_c", col_c)
	mat.set_shader_parameter("unstable_mode", 1.0 if unstable else 0.0)
	mat.set_shader_parameter("shiny_boost", 1.0 if is_shiny else 0.0)

	return {
		"texture": base_tex,
		"material": mat,
		"is_custom_sprite": false,
		"is_triple": true,
		"source_path": "procedural_tricore_shader",
		"variant": VARIANT_BADASS,
		"variant_index": 0,
		"sprite_key": "procedural_tricore",
		"available_count": custom_paths.size() + 1,
	}


static func apply_triple_fusion_visual(
	target_node: CanvasItem,
	species_refs: Array,
	is_shiny: bool = false,
	variant_index: int = 0,
	unstable: bool = false
) -> Dictionary:
	var vis := build_triple_fusion_visual(species_refs, is_shiny, variant_index, unstable)
	_apply_visual_dict(target_node, vis, is_shiny)
	return vis


static func get_available_sprites(creature: Dictionary) -> Array[Dictionary]:
	PortedDexLoader.ensure_loaded()
	PortedDexLoader.ensure_manifest_loaded()
	var options: Array[Dictionary] = []

	if bool(creature.get("is_triple_fused", false)):
		var triple_ids: Array = creature.get("triple_species_ids", []) as Array
		if triple_ids.size() == 3:
			var if_entry := TriCoreRegistry.find_if_triple_entry_for_parents(triple_ids)
			if not if_entry.is_empty():
				var if_sp_id := str(if_entry.get("species_id", ""))
				var if_sp_path := str(if_entry.get("sprite_path", ""))
				if not if_sp_path.is_empty() and (ResourceLoader.exists(if_sp_path) or FileAccess.file_exists(if_sp_path)):
					options.append({
						"key": "if_triple:%s" % if_sp_id,
						"label": "OFFICIAL IF · %s" % str(if_entry.get("display_name", if_sp_id)).to_upper(),
						"category": "BADASS",
						"texture_path": if_sp_path,
						"artist": str(if_entry.get("artist", "Pokemon Infinite Fusion")),
					})
			var manifest_entry := PortedDexLoader.get_manifest_triple_variants(triple_ids)
			var pri_list: Array = manifest_entry.get("primary", []) as Array
			for i in range(pri_list.size()):
				var p := str(pri_list[i]).strip_edges()
				if p.is_empty() or not PortedDexLoader._path_exists_on_disk(p):
					continue
				options.append({
					"key": "triple:%d" % i,
					"label": "TRI-CORE" if i == 0 else "TRI-CORE #%d" % (i + 1),
					"category": "BADASS",
					"texture_path": p,
					"artist": PortedDexLoader.get_manifest_sprite_artist(p),
				})
			var alt_list: Array = manifest_entry.get("alts", []) as Array
			var alt_idx := 0
			for raw_alt in alt_list:
				var ap := str(raw_alt).strip_edges()
				if ap.is_empty() or not PortedDexLoader._path_exists_on_disk(ap):
					continue
				options.append({
					"key": "alt:%d" % alt_idx,
					"label": "TRI-ALT #%d" % (alt_idx + 1),
					"category": "ALT",
					"texture_path": ap,
					"artist": PortedDexLoader.get_manifest_sprite_artist(ap),
				})
				alt_idx += 1
		options.append({
			"key": "procedural_tricore",
			"label": "TRI-CORE AURA SHADER",
			"category": "PROCEDURAL",
			"texture_path": "",
			"artist": "Procedural Tri-Core",
		})
		return options

	if bool(creature.get("is_fused", false)):
		var h_id := str(creature.get("head_species_id", creature.get("head_id", ""))).strip_edges().to_lower()
		var b_id := str(creature.get("body_species_id", creature.get("body_id", ""))).strip_edges().to_lower()

		# 0. Ported Infinite Fusion Manifest primary + custom alts (a/b/c/d) via SpriteRegistry
		var pair_k := "%s.%s" % [_normalize_species_slug(h_id), _normalize_species_slug(b_id)]
		if SpriteRegistry.has_manifest_entry(pair_k):
			var total_if := SpriteRegistry.get_alt_count(pair_k)
			for ai in range(total_if):
				options.append({
					"key": "if_alt:%d" % ai,
					"label": SpriteRegistry.get_alt_label(pair_k, ai),
					"category": "BADASS" if ai == 0 else "ALT",
					"texture_path": SpriteRegistry.get_battle_sprite_path(pair_k, ai, false),
					"artist": "Pokemon Infinite Fusion",
				})

		# 1. All custom BADASS sprites (dual-variant _badass.png + manifest primary badass + numbered alts)
		var direct_b := _resolve_direct_custom_fusion_path(h_id, b_id, VARIANT_BADASS)
		var badass_paths := PortedDexLoader.resolve_fusion_variant_paths(h_id, b_id, VARIANT_BADASS)
		if not direct_b.is_empty() and not badass_paths.has(direct_b):
			badass_paths.insert(0, direct_b)
		for i in range(badass_paths.size()):
			var p := badass_paths[i]
			options.append({
				"key": "badass:%d" % i,
				"label": "BADASS" if i == 0 else "ALT #%d (BADASS)" % (i + 1),
				"category": "BADASS" if i == 0 else "ALT",
				"texture_path": p,
				"artist": PortedDexLoader.get_manifest_sprite_artist(p),
			})

		# 2. All custom REFERENCE sprites (dual-variant _ref.png + manifest reference alts)
		var direct_r := _resolve_direct_custom_fusion_path(h_id, b_id, VARIANT_REFERENCE)
		var ref_paths := PortedDexLoader.resolve_fusion_variant_paths(h_id, b_id, VARIANT_REFERENCE)
		if not direct_r.is_empty() and not ref_paths.has(direct_r):
			ref_paths.insert(0, direct_r)
		for i in range(ref_paths.size()):
			var p := ref_paths[i]
			options.append({
				"key": "reference:%d" % i,
				"label": "REFERENCE" if i == 0 else "REFERENCE #%d" % (i + 1),
				"category": "REFERENCE",
				"texture_path": p,
				"artist": PortedDexLoader.get_manifest_sprite_artist(p),
			})

		# 3. Any additional manifest community alts
		var manifest_entry := PortedDexLoader.get_manifest_variants(h_id, b_id)
		var alt_idx := 0
		for raw_alt in (manifest_entry.get("alts", []) as Array):
			var ap := str(raw_alt).strip_edges()
			if ap.is_empty() or not PortedDexLoader._path_exists_on_disk(ap):
				continue
			options.append({
				"key": "alt:%d" % alt_idx,
				"label": "ALT #%d" % (alt_idx + 1),
				"category": "ALT",
				"texture_path": ap,
				"artist": PortedDexLoader.get_manifest_sprite_artist(ap),
			})
			alt_idx += 1

		# 4. Always include procedural Apex & Cyber shader options
		options.append({
			"key": "procedural_badass",
			"label": "APEX SHADER",
			"category": "PROCEDURAL",
			"texture_path": "",
			"artist": "Procedural Apex",
		})
		options.append({
			"key": "procedural_reference",
			"label": "CYBER SHADER",
			"category": "PROCEDURAL",
			"texture_path": "",
			"artist": "Procedural Cyber",
		})
		return options

	# Unfused creature: default base sprite + any extra <species_id>_*.png alt skins
	var sp_id := str(creature.get("species_id", "kindlony")).strip_edges().to_lower()
	var base_path := PortedDexLoader.resolve_base_sprite_path(sp_id)
	options.append({
		"key": "base:default",
		"label": "DEFAULT",
		"category": "BADASS",
		"texture_path": base_path,
		"artist": PortedDexLoader.get_manifest_sprite_artist(base_path) if not base_path.is_empty() else "",
	})
	for alt_opt in PortedDexLoader.resolve_unfused_alt_sprites(sp_id):
		options.append(alt_opt)
	return options


static func resolve_effective_sprite_key(mon: Dictionary) -> String:
	var explicit_key := str(mon.get("selected_sprite_key", "")).strip_edges().to_lower()
	if not explicit_key.is_empty():
		return explicit_key

	var gs := _get_game_state()
	if gs != null and gs.has_method("get_preferred_species_sprite"):
		if bool(mon.get("is_triple_fused", false)):
			var t_ids: Array = mon.get("triple_species_ids", []) as Array
			if t_ids.size() == 3:
				var t_pref := str(gs.call("get_preferred_species_sprite", "%s.%s.%s" % [str(t_ids[0]), str(t_ids[1]), str(t_ids[2])]))
				if not t_pref.is_empty():
					return t_pref
		elif bool(mon.get("is_fused", false)):
			var h_id := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
			var b_id := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
			var pair_pref := str(gs.call("get_preferred_species_sprite", "%s.%s" % [h_id, b_id]))
			if not pair_pref.is_empty():
				return pair_pref
		else:
			var sp_id := str(mon.get("species_id", "")).strip_edges().to_lower()
			var sp_pref := str(gs.call("get_preferred_species_sprite", sp_id))
			if not sp_pref.is_empty():
				return sp_pref
	return ""


static func apply_sprite_option(
	target_node: CanvasItem,
	creature: Dictionary,
	option: Dictionary
) -> Dictionary:
	var is_shiny: bool = bool(creature.get("is_shiny", creature.get("shiny", false)))
	var opt_key := str(option.get("key", "")).strip_edges().to_lower()
	var tex_path := str(option.get("texture_path", "")).strip_edges()

	if opt_key.begins_with("if_alt:"):
		var ai_str := opt_key.get_slice(":", 1)
		var ai := maxi(0, int(ai_str)) if ai_str.is_valid_int() else 0
		var sr_res := SpriteRegistry.apply_battle_sprite(target_node, creature, ai, is_shiny)
		if bool(sr_res.get("ok", false)):
			return {
				"texture": sr_res.get("texture"),
				"material": target_node.material if is_instance_valid(target_node) else null,
				"is_custom_sprite": true,
				"from_if_manifest": bool(sr_res.get("from_manifest", true)),
				"source_path": SpriteRegistry.get_battle_sprite_path(str(sr_res.get("key", "")), ai, is_shiny),
				"variant": VARIANT_BADASS,
				"variant_index": ai,
				"sprite_key": opt_key,
			}

	if bool(creature.get("is_triple_fused", false)):
		var t_ids: Array = creature.get("triple_species_ids", []) as Array
		var unstable: bool = bool(creature.get("is_unstable_chimera", false))
		if opt_key == "procedural_tricore":
			var p_vis := build_triple_fusion_visual(t_ids, is_shiny, 0, unstable)
			var base_tex: Texture2D = null
			for ref in t_ids:
				base_tex = _resolve_base_texture(ref)
				if base_tex != null:
					break
			var mat := ShaderMaterial.new()
			mat.shader = _get_tricore_shader()
			mat.set_shader_parameter("core_color_a", _resolve_species_primary_color(t_ids[0]) if t_ids.size() > 0 else Color(1.0, 0.50, 0.18))
			mat.set_shader_parameter("core_color_b", _resolve_species_primary_color(t_ids[1]) if t_ids.size() > 1 else Color(0.18, 0.92, 1.0))
			mat.set_shader_parameter("core_color_c", _resolve_species_primary_color(t_ids[2]) if t_ids.size() > 2 else Color(0.32, 0.96, 0.50))
			mat.set_shader_parameter("unstable_mode", 1.0 if unstable else 0.0)
			mat.set_shader_parameter("shiny_boost", 1.0 if is_shiny else 0.0)
			p_vis["texture"] = base_tex
			p_vis["material"] = mat
			p_vis["is_custom_sprite"] = false
			p_vis["source_path"] = "procedural_tricore_shader"
			p_vis["sprite_key"] = "procedural_tricore"
			_apply_visual_dict(target_node, p_vis, is_shiny)
			return p_vis
		if not tex_path.is_empty():
			var custom_tex: Texture2D = ResourceLoader.load(tex_path) as Texture2D if ResourceLoader.exists(tex_path) else PortedDexLoader.get_texture_cached(tex_path)
			if custom_tex != null:
				var if_ent_o := TriCoreRegistry.find_if_triple_entry_for_parents(t_ids)
				var sp_key_o := str(if_ent_o.get("species_id", str(t_ids[0]) if not t_ids.is_empty() else "triple"))
				var ded_sh_o := false
				if is_shiny and not if_ent_o.is_empty():
					var sh_p_o := str(if_ent_o.get("shiny_sprite_path", "")).strip_edges()
					if not sh_p_o.is_empty() and (ResourceLoader.exists(sh_p_o) or FileAccess.file_exists(sh_p_o)):
						custom_tex = ResourceLoader.load(sh_p_o) as Texture2D if ResourceLoader.exists(sh_p_o) else PortedDexLoader.get_texture_cached(sh_p_o)
						ded_sh_o = true
				var c_vis := {
					"texture": custom_tex,
					"material": null if (not is_shiny or ded_sh_o) else ShinyVisuals.make_shiny_material_2d(sp_key_o),
					"is_custom_sprite": true,
					"uses_dedicated_shiny": ded_sh_o,
					"is_triple": true,
					"source_path": tex_path,
					"variant": VARIANT_BADASS,
					"variant_index": maxi(0, int(opt_key.get_slice(":", 1))) if (opt_key.contains(":") and opt_key.get_slice(":", 1).is_valid_int()) else 0,
					"sprite_key": opt_key,
				}
				_apply_visual_dict(target_node, c_vis, is_shiny)
				return c_vis
		var idx := maxi(0, int(opt_key.get_slice(":", 1))) if opt_key.contains(":") else 0
		return apply_triple_fusion_visual(target_node, t_ids, is_shiny, idx, unstable)

	if bool(creature.get("is_fused", false)):
		var h_id := str(creature.get("head_species_id", creature.get("head_id", ""))).strip_edges().to_lower()
		var b_id := str(creature.get("body_species_id", creature.get("body_id", ""))).strip_edges().to_lower()
		if opt_key == "procedural_badass" or opt_key == "procedural_reference":
			var p_var := VARIANT_REFERENCE if opt_key == "procedural_reference" else VARIANT_BADASS
			var vis := _build_procedural_fusion_visual(h_id, b_id, is_shiny, p_var)
			_apply_visual_dict(target_node, vis, is_shiny)
			return vis
		if not tex_path.is_empty():
			var custom_tex := PortedDexLoader.get_texture_cached(tex_path)
			if custom_tex != null:
				var f_sh_mat: ShaderMaterial = ShinyVisuals.make_shiny_material_2d("%s_%s" % [h_id, b_id]) if is_shiny else null
				var c_vis := {
					"texture": custom_tex,
					"material": f_sh_mat,
					"is_custom_sprite": true,
					"source_path": tex_path,
					"variant": VARIANT_REFERENCE if opt_key.begins_with("reference:") else VARIANT_BADASS,
					"variant_index": maxi(0, int(opt_key.get_slice(":", 1))) if opt_key.contains(":") else 0,
					"sprite_key": opt_key,
				}
				_apply_visual_dict(target_node, c_vis, is_shiny)
				return c_vis
		var fallback_var := VARIANT_REFERENCE if opt_key.begins_with("reference") else VARIANT_BADASS
		var fallback_idx := maxi(0, int(opt_key.get_slice(":", 1))) if opt_key.contains(":") else 0
		return apply_fusion_visual(target_node, h_id, b_id, is_shiny, "", fallback_var, fallback_idx)

	# Unfused sprite option
	var sp_id := str(creature.get("species_id", "kindlony")).strip_edges().to_lower()
	var tex: Texture2D = ShinyVisuals.load_dedicated_shiny_texture(sp_id) if is_shiny else null
	var used_dedicated_shiny := (tex != null)
	if tex == null and not tex_path.is_empty():
		tex = PortedDexLoader.get_texture_cached(tex_path)
	if tex == null:
		tex = _resolve_base_texture(sp_id)
	var u_sh_mat: ShaderMaterial = ShinyVisuals.make_shiny_material_2d(sp_id) if (is_shiny and not used_dedicated_shiny) else null
	var u_vis := {
		"texture": tex,
		"material": u_sh_mat,
		"uses_dedicated_shiny": used_dedicated_shiny,
		"is_custom_sprite": used_dedicated_shiny or (not tex_path.is_empty()),
		"source_path": ShinyVisuals.get_shiny_sprite_path(sp_id) if used_dedicated_shiny else (tex_path if not tex_path.is_empty() else sp_id),
		"variant": "",
		"variant_index": 0,
		"sprite_key": opt_key if not opt_key.is_empty() else ("base:shiny" if is_shiny else "base:default"),
	}
	_apply_visual_dict(target_node, u_vis, is_shiny and (not used_dedicated_shiny) and u_sh_mat == null)
	return u_vis


static func _build_procedural_fusion_visual(
	head_ref: Variant,
	body_ref: Variant,
	is_shiny: bool,
	clean_var: String
) -> Dictionary:
	var head_col: Color = _resolve_species_primary_color(head_ref)
	var body_col: Color = _resolve_species_primary_color(body_ref)
	var head_sec: Color = _resolve_species_secondary_color(head_ref, body_col)
	var h_slug := _normalize_species_slug(head_ref)
	var b_slug := _normalize_species_slug(body_ref)

	var comp_tex: Texture2D = build_procedural_composite_texture(h_slug, b_slug, is_shiny, clean_var)
	var is_comp: bool = (comp_tex != null)
	if comp_tex == null:
		comp_tex = _resolve_base_texture(body_ref)
		if comp_tex == null:
			comp_tex = _resolve_base_texture(head_ref)

	var mat := ShaderMaterial.new()
	if clean_var == VARIANT_REFERENCE:
		var theme_info := get_reference_theme_info(h_slug, b_slug)
		var t_glow := Color(str(theme_info.get("glow", "#78F8FF")))
		mat.shader = _get_badass_shader() if is_comp else _get_reference_shader()
		if is_comp:
			mat.set_shader_parameter("head_primary", t_glow)
			mat.set_shader_parameter("head_secondary", head_sec)
			mat.set_shader_parameter("apex_aura_color", t_glow)
			mat.set_shader_parameter("swap_strength", 0.0)
			mat.set_shader_parameter("shiny_boost", 0.35 if is_shiny else 0.0)
		else:
			mat.set_shader_parameter("head_primary", head_col.lightened(0.18))
			mat.set_shader_parameter("head_secondary", head_sec)
			mat.set_shader_parameter("shiny_boost", 1.0 if is_shiny else 0.0)
	else:
		# When we already pixel-composited Head+Body cleanly, keep swap_strength=0.0 so the
		# shader preserves 100% of our true pixel-art colors while adding only subtle Apex rim pulse!
		mat.shader = _get_badass_shader()
		mat.set_shader_parameter("head_primary", head_col)
		mat.set_shader_parameter("head_secondary", head_sec)
		mat.set_shader_parameter("apex_aura_color", head_col.lerp(Color(1.0, 0.78, 0.28, 1.0), 0.45))
		mat.set_shader_parameter("swap_strength", 0.0 if is_comp else 0.62)
		mat.set_shader_parameter("shiny_boost", 0.35 if is_shiny else 0.0)

	return {
		"texture": comp_tex,
		"material": mat,
		"is_custom_sprite": false,
		"is_procedural_composite": is_comp,
		"source_path": "procedural_composite:%s_%s_%s" % [h_slug, b_slug, clean_var] if is_comp else "procedural_%s_shader" % clean_var,
		"variant": clean_var,
		"variant_index": 0,
		"head_color": head_col,
		"body_color": body_col,
		"available_count": get_available_variants(head_ref, body_ref).size(),
		"sprite_key": "procedural_%s" % clean_var,
	}


static func _normalize_species_slug(species_ref: Variant) -> String:
	var slug := str(species_ref).strip_edges().to_lower()
	if slug.is_valid_int():
		var mapped := PortedDexLoader.get_species_id_for_dex(int(slug))
		if not mapped.is_empty():
			return mapped
	return slug


static func _strip_fusion_form_suffix(slug: String) -> String:
	const FORM_SUFFIXES: PackedStringArray = [
		"_incarnate", "_therian", "_ordinary", "_resolute",
		"_single_strike", "_rapid_strike", "_50", "_complete",
		"_aria", "_pirouette", "_sky", "_land", "_unbound",
		"_ice", "_shadow", "_origin", "_crowned",
		"_dawn_wings", "_dusk_mane", "_ultra",
		"_fan", "_frost", "_heat", "_mow", "_wash",
	]
	for sfx in FORM_SUFFIXES:
		if slug.ends_with(sfx) and slug.length() > sfx.length():
			return slug.substr(0, slug.length() - sfx.length())
	return slug


static func _resolve_direct_custom_fusion_path(head_ref: Variant, body_ref: Variant, variant: String = VARIANT_BADASS) -> String:
	var h_slug := _normalize_species_slug(head_ref)
	var b_slug := _normalize_species_slug(body_ref)
	if h_slug.is_empty() or b_slug.is_empty():
		return ""
	var norm_var := normalize_variant(variant)
	var h_base := _strip_fusion_form_suffix(h_slug)
	var b_base := _strip_fusion_form_suffix(b_slug)
	var slug_pairs: Array[Array] = [[h_slug, b_slug]]
	if h_base != h_slug or b_base != b_slug:
		slug_pairs.append([h_base, b_base])
	var candidates: Array[String] = []
	for sp in slug_pairs:
		var hs: String = str(sp[0])
		var bs: String = str(sp[1])
		# Priority 1: Imported Pokémon Infinite Fusion sprite in res://assets/sprites/fusions/imported/
		candidates.append("%s/%s_%s.png" % [IMPORTED_FUSIONS_DIR, hs, bs])
		candidates.append("%s/%s.%s.png" % [IMPORTED_FUSIONS_DIR, hs, bs])
		# Priority 2: Dual-Variant Badass & Reference sprites in res://assets/sprites/fusions/
		if norm_var == VARIANT_REFERENCE:
			candidates.append("%s/%s_%s_ref.png" % [CUSTOM_FUSIONS_DIR, hs, bs])
			candidates.append("%s/%s.%s_ref.png" % [CUSTOM_FUSIONS_DIR, hs, bs])
		else:
			candidates.append("%s/%s_%s_badass.png" % [CUSTOM_FUSIONS_DIR, hs, bs])
			candidates.append("%s/%s.%s_badass.png" % [CUSTOM_FUSIONS_DIR, hs, bs])
			candidates.append("%s/%s_%s.png" % [CUSTOM_FUSIONS_DIR, hs, bs])
			candidates.append("%s/%s.%s.png" % [CUSTOM_FUSIONS_DIR, hs, bs])
	if norm_var != VARIANT_REFERENCE:
		var h_dex := PortedDexLoader.get_dex_id_for_species(h_slug)
		var b_dex := PortedDexLoader.get_dex_id_for_species(b_slug)
		if h_dex > 0 and b_dex > 0:
			candidates.append("%s/%d_%d.png" % [CUSTOM_FUSIONS_DIR, h_dex, b_dex])
			candidates.append("%s/%d.%d.png" % [CUSTOM_FUSIONS_DIR, h_dex, b_dex])
	for p in candidates:
		if ResourceLoader.exists(p) or FileAccess.file_exists(p):
			return p
	return ""


static func _resolve_species_color_ramp(species_slug: String) -> Array:
	if SPECIES_PALETTE_RAMPS.has(species_slug):
		return SPECIES_PALETTE_RAMPS[species_slug] as Array
	var gs := _get_game_state()
	var sp_data: Dictionary = gs.call("get_species_data", species_slug) if (gs != null and gs.has_method("get_species_data")) else {}
	var types_raw: Variant = sp_data.get("types", ["Normal"])
	if types_raw is Array and not (types_raw as Array).is_empty():
		var t0 := str((types_raw as Array)[0]).strip_edges().to_lower()
		if ELEMENT_COLOR_RAMPS.has(t0):
			return ELEMENT_COLOR_RAMPS[t0] as Array
	return ELEMENT_COLOR_RAMPS["normal"] as Array


static func _compute_opaque_bounds(img: Image) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			if img.get_pixel(x, y).a8 >= 128:
				if x < min_x:
					min_x = x
				if x > max_x:
					max_x = x
				if y < min_y:
					min_y = y
				if y > max_y:
					max_y = y
	if max_x < min_x or max_y < min_y:
		return Rect2i(8, 8, maxi(1, w - 16), maxi(1, h - 16))
	return Rect2i(maxi(0, min_x - 2), maxi(0, min_y - 2), mini(w - maxi(0, min_x - 2), max_x - min_x + 5), mini(h - maxi(0, min_y - 2), max_y - min_y + 5))


static func _get_species_anchor_info(slug: String, img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	if SPECIES_HEAD_ANCHORS.has(slug) and w == 96 and h == 96:
		return SPECIES_HEAD_ANCHORS[slug] as Dictionary
	var bb := _compute_opaque_bounds(img)
	var hw := maxi(12, int(roundf(float(bb.size.x) * 0.48)))
	var hh := maxi(12, int(roundf(float(bb.size.y) * 0.46)))
	var hr := Rect2i(bb.position.x, bb.position.y, mini(hw, w - bb.position.x), mini(hh, h - bb.position.y))
	return {
		"head_rect": hr,
		"attach": Vector2i(hr.position.x + hr.size.x / 2, hr.position.y + hr.size.y / 2),
		"erase_r": Vector2i(maxi(8, hr.size.x / 2 - 2), maxi(8, hr.size.y / 2 - 2)),
		"scale": 0.96,
	}


static func _remap_body_pixel_to_ramp(px: Color, ramp: Array, is_shiny: bool) -> Color:
	var lum := px.r * 0.299 + px.g * 0.587 + px.b * 0.114
	var mx := maxf(px.r, maxf(px.g, px.b))
	var mn := minf(px.r, minf(px.g, px.b))
	var sat := (mx - mn) / maxf(0.001, mx)

	var c_deep: Color = ramp[0] as Color
	var c_mid: Color = ramp[1] as Color
	var c_hi: Color = ramp[2] as Color
	var c_acc: Color = ramp[3] as Color
	if is_shiny:
		c_mid = c_mid.lerp(Color("#FFD24C"), 0.28)
		c_hi = c_hi.lerp(Color("#FFF296"), 0.35)
		c_acc = Color("#FFE872")

	# Preserve crisp dark pixel outlines cleanly tinted toward Head's shadow color
	if lum < 0.14:
		return Color(c_deep.r * 0.32, c_deep.g * 0.32, c_deep.b * 0.32, px.a)

	# Remap high-saturation glowing accents (magma cracks, tribal aqua runes, crests, fins) -> Head accent glow!
	if sat > 0.36 and lum > 0.24:
		var t_acc := clampf((lum - 0.24) / 0.58, 0.0, 1.0)
		var out_acc := c_hi.lerp(c_acc, t_acc)
		return Color(out_acc.r, out_acc.g, out_acc.b, px.a)

	# Remap core body scale tones along Head's 3-stop scale ramp
	var out_col: Color
	if lum < 0.48:
		out_col = c_deep.lerp(c_mid, clampf((lum - 0.14) / 0.34, 0.0, 1.0))
	else:
		out_col = c_mid.lerp(c_hi, clampf((lum - 0.48) / 0.42, 0.0, 1.0))
	return Color(out_col.r, out_col.g, out_col.b, px.a)


static func build_procedural_composite_texture(head_slug: String, body_slug: String, is_shiny: bool = false, variant: String = VARIANT_BADASS) -> ImageTexture:
	var h_id := _normalize_species_slug(head_slug)
	var b_id := _normalize_species_slug(body_slug)
	var norm_var := normalize_variant(variant)
	if h_id.is_empty() or b_id.is_empty():
		return null

	var cache_key := "%s_%s_%s_%s" % [h_id, b_id, norm_var, "s" if is_shiny else "n"]
	if _composite_lru.has(cache_key):
		return _composite_lru[cache_key] as ImageTexture

	var body_tex := _resolve_base_texture(b_id)
	var head_tex := _resolve_base_texture(h_id)
	if body_tex == null:
		return null
	var body_src := body_tex.get_image()
	if body_src == null or body_src.is_empty():
		return null

	var body_img := body_src.duplicate() as Image
	if body_img.is_compressed():
		body_img.decompress()
	if body_img.get_format() != Image.FORMAT_RGBA8:
		body_img.convert(Image.FORMAT_RGBA8)

	var bw := body_img.get_width()
	var bh := body_img.get_height()
	var head_ramp: Array = _resolve_species_color_ramp(h_id)
	var use_ref_theme: bool = (norm_var == VARIANT_REFERENCE)
	if use_ref_theme:
		var t_info := get_reference_theme_info(h_id, b_id)
		var raw_r: Array = t_info.get("ramp", []) as Array
		if raw_r.size() == 4:
			head_ramp = [Color(str(raw_r[0])), Color(str(raw_r[1])), Color(str(raw_r[2])), Color(str(raw_r[3]))]
	var body_anchor := _get_species_anchor_info(b_id, body_img)
	var b_attach: Vector2i = body_anchor["attach"] as Vector2i
	var b_erase_r: Vector2i = body_anchor["erase_r"] as Vector2i

	# 1. Remap Body species pixels cleanly to Head's elemental primary/secondary/accent ramp!
	var out_img := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	out_img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var b_bb := _compute_opaque_bounds(body_img)
	for y in range(b_bb.position.y, mini(bh, b_bb.end.y)):
		for x in range(b_bb.position.x, mini(bw, b_bb.end.x)):
			var px := body_img.get_pixel(x, y)
			if px.a8 < 128:
				continue
			out_img.set_pixel(x, y, _remap_body_pixel_to_ramp(px, head_ramp, is_shiny))

	# 2. Composite Head species' head/crest region onto Body's head anchor point!
	if head_tex != null and h_id != b_id:
		var head_src := head_tex.get_image()
		if head_src != null and not head_src.is_empty():
			var head_img := head_src.duplicate() as Image
			if head_img.is_compressed():
				head_img.decompress()
			if head_img.get_format() != Image.FORMAT_RGBA8:
				head_img.convert(Image.FORMAT_RGBA8)

			var head_anchor := _get_species_anchor_info(h_id, head_img)
			var hr: Rect2i = head_anchor["head_rect"] as Rect2i
			var h_scale: float = float(head_anchor.get("scale", 0.96))

			# Carve out Body's original head protrusion inside attach ellipse so old jaw/horns don't ghost behind!
			var erx := maxf(6.0, float(b_erase_r.x))
			var ery := maxf(6.0, float(b_erase_r.y))
			for cy in range(maxi(0, b_attach.y - int(ery) - 2), mini(bh, b_attach.y + int(ery) + 2)):
				for cx in range(maxi(0, b_attach.x - int(erx) - 2), mini(bw, b_attach.x + int(erx) + 2)):
					var dx := (float(cx - b_attach.x)) / erx
					var dy := (float(cy - b_attach.y)) / ery
					# Keep rear-right neck/shoulder intact below neck line (dx >= 0.42 && dy >= -0.25), clear full upper crest/horns & front snout
					if dx * dx + dy * dy <= 0.95 and (dx < 0.42 or dy < -0.25):
						out_img.set_pixel(cx, cy, Color(0.0, 0.0, 0.0, 0.0))

			# Stamp Head's pixel-crisp head/crest patch (nearest-neighbor) with smooth elliptical neck blend
			var dst_w := maxi(8, int(roundf(float(hr.size.x) * h_scale)))
			var dst_h := maxi(8, int(roundf(float(hr.size.y) * h_scale)))
			var dst_x0 := b_attach.x - dst_w / 2
			var dst_y0 := b_attach.y - dst_h / 2
			var hcx := float(dst_w) * 0.5
			var hcy := float(dst_h) * 0.5
			var hrx := maxf(4.0, float(dst_w) * 0.52)
			var hry := maxf(4.0, float(dst_h) * 0.52)
			for dy_i in range(dst_h):
				var ty := dst_y0 + dy_i
				if ty < 0 or ty >= bh:
					continue
				var sy := clampi(hr.position.y + int(floorf(float(dy_i) / h_scale)), 0, head_img.get_height() - 1)
				for dx_i in range(dst_w):
					var tx := dst_x0 + dx_i
					if tx < 0 or tx >= bw:
						continue
					# Elliptical neck trim ONLY on the inner-right/bottom join edge so outer horns/snout stay 100% intact!
					var nx := (float(dx_i) - hcx) / hrx
					var ny := (float(dy_i) - hcy) / hry
					if nx > 0.15 and ny > 0.10 and (nx * nx + ny * ny) > 0.92:
						continue
					var sx := clampi(hr.position.x + int(floorf(float(dx_i) / h_scale)), 0, head_img.get_width() - 1)
					var hp := head_img.get_pixel(sx, sy)
					if hp.a8 < 128:
						continue
					if use_ref_theme:
						hp = _remap_body_pixel_to_ramp(hp, head_ramp, is_shiny)
					elif is_shiny:
						hp = hp.lerp(Color("#FFE872"), 0.22)
						hp.a = 1.0
					out_img.set_pixel(tx, ty, hp)

	# 3. Crisp 1px dark-tinted outline seal pass so merged silhouette has zero white halo or raw seam
	var c_outline: Color = (head_ramp[0] as Color).darkened(0.68)
	c_outline.a = 1.0
	var edge_pts: Array[Vector2i] = []
	for y in range(1, bh - 1):
		for x in range(1, bw - 1):
			if out_img.get_pixel(x, y).a8 >= 128:
				continue
			if (
				out_img.get_pixel(x - 1, y).a8 >= 128
				or out_img.get_pixel(x + 1, y).a8 >= 128
				or out_img.get_pixel(x, y - 1).a8 >= 128
				or out_img.get_pixel(x, y + 1).a8 >= 128
			):
				edge_pts.append(Vector2i(x, y))
	for ep in edge_pts:
		out_img.set_pixel(ep.x, ep.y, c_outline)

	var result_tex := ImageTexture.create_from_image(out_img)
	_composite_lru[cache_key] = result_tex
	_composite_lru_order.append(cache_key)
	while _composite_lru_order.size() > MAX_COMPOSITE_CACHE:
		var evict_k: String = _composite_lru_order.pop_front()
		_composite_lru.erase(evict_k)
	return result_tex


static func clear_composite_cache() -> void:
	_composite_lru.clear()
	_composite_lru_order.clear()


static func _apply_visual_dict(target_node: CanvasItem, vis: Dictionary, is_shiny: bool) -> void:
	if target_node == null:
		return
	target_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex: Texture2D = vis.get("texture") as Texture2D
	if target_node is Sprite2D:
		(target_node as Sprite2D).texture = tex
	elif target_node is TextureRect:
		(target_node as TextureRect).texture = tex
	var mat := vis.get("material") as ShaderMaterial
	target_node.material = mat
	if mat == null and is_shiny and not bool(vis.get("uses_dedicated_shiny", false)):
		target_node.modulate = Color(1.16, 1.08, 0.72, 1.0)
	else:
		target_node.modulate = Color.WHITE


static func apply_creature_icon(target_node: CanvasItem, mon: Dictionary) -> Dictionary:
	## Applies a crisp 32x32 TEXTURE_FILTER_NEAREST party/box menu icon via SpriteRegistry
	## for all ported Infinite Fusion Base, 2-Way Fusion, and Triple Fusion entries (with Shiny
	## shader/palette support), falling back seamlessly to `apply_creature_visual()` for Mesozoic natives.
	if target_node == null:
		return {}
	target_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sr_key := SpriteRegistry.resolve_creature_key(mon)
	if not sr_key.is_empty() and SpriteRegistry.has_manifest_entry(sr_key):
		var sr_alt := SpriteRegistry.get_creature_alt_index(mon)
		var ic_tex := SpriteRegistry.get_menu_icon(sr_key, sr_alt)
		if ic_tex != null:
			var is_sh := bool(mon.get("is_shiny", mon.get("shiny", false)))
			if target_node is TextureRect:
				(target_node as TextureRect).texture = ic_tex
			elif target_node is Sprite2D:
				(target_node as Sprite2D).texture = ic_tex
			SpriteRegistry.apply_shiny_presentation(target_node, sr_key, is_sh, sr_alt)
			return {
				"texture": ic_tex,
				"material": target_node.material,
				"is_custom_sprite": true,
				"from_if_manifest": true,
				"is_icon": true,
				"source_path": sr_key,
				"variant_index": sr_alt,
			}
	var if_entry: Dictionary = {}
	if bool(mon.get("is_triple_fused", false)):
		var t_ids: Array = mon.get("triple_species_ids", []) as Array
		if t_ids.size() == 3:
			if_entry = TriCoreRegistry.find_if_triple_entry_for_parents(t_ids)
	if if_entry.is_empty():
		var direct_sp := str(mon.get("triple_species_id", mon.get("species_id", ""))).strip_edges().to_lower()
		if not direct_sp.is_empty():
			if_entry = TriCoreRegistry.get_if_triple_entry_by_id(direct_sp)
	if not if_entry.is_empty():
		var icon_p := str(if_entry.get("icon_path", "")).strip_edges()
		if not icon_p.is_empty() and (ResourceLoader.exists(icon_p) or FileAccess.file_exists(icon_p)):
			var ic_tex: Texture2D = ResourceLoader.load(icon_p) as Texture2D if ResourceLoader.exists(icon_p) else PortedDexLoader.get_texture_cached(icon_p)
			if ic_tex != null:
				var is_sh := bool(mon.get("is_shiny", mon.get("shiny", false)))
				var sp_id := str(if_entry.get("species_id", "zekyushiram"))
				var sh_mat: ShaderMaterial = ShinyVisuals.make_shiny_material_2d(sp_id) if is_sh else null
				var vis := {
					"texture": ic_tex,
					"material": sh_mat,
					"is_custom_sprite": true,
					"is_icon": true,
					"source_path": icon_p,
					"triple_species_id": sp_id,
				}
				_apply_visual_dict(target_node, vis, is_sh)
				return vis
	return apply_creature_visual(target_node, mon)


static func apply_creature_visual(target_node: CanvasItem, mon: Dictionary) -> Dictionary:
	var form_id_cur := str(mon.get("current_form_id", "")).strip_edges().to_lower()
	var is_reg_leg_form := not form_id_cur.is_empty() and LegendaryFormManager.has_form(form_id_cur)
	var has_leg_form := DeoxysFormDB.is_deoxys_member(mon) or is_reg_leg_form
	var effective_key := "" if has_leg_form else resolve_effective_sprite_key(mon)
	if not effective_key.is_empty():
		var options := get_available_sprites(mon)
		for opt in options:
			if str(opt.get("key", "")) == effective_key:
				return apply_sprite_option(target_node, mon, opt)
		# Handle explicit procedural keys even if somehow absent
		if effective_key == "procedural_badass" or effective_key == "procedural_reference" or effective_key == "procedural_tricore":
			return apply_sprite_option(target_node, mon, { "key": effective_key, "texture_path": "" })

	var is_shiny: bool = bool(mon.get("is_shiny", mon.get("shiny", false)))
	var mon_alt_idx := SpriteRegistry.get_creature_alt_index(mon)
	if not is_reg_leg_form and bool(mon.get("is_triple_fused", false)):
		var t_ids: Array = mon.get("triple_species_ids", []) as Array
		var unstable := bool(mon.get("is_unstable_chimera", false))
		return apply_triple_fusion_visual(target_node, t_ids, is_shiny, mon_alt_idx, unstable)
	if not is_reg_leg_form and bool(mon.get("is_fused", false)):
		var h_id := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
		var b_id := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
		var variant := normalize_variant(str(mon.get("fusion_sprite_variant", VARIANT_BADASS)))
		return apply_fusion_visual(target_node, h_id, b_id, is_shiny, "", variant, mon_alt_idx)

	var sp_id := LegendaryFormManager.resolve_effective_visual_species_id(mon)
	var tex := ShinyVisuals.load_dedicated_shiny_texture(sp_id) if is_shiny else null
	var mat: ShaderMaterial = null
	var used_dedicated_shiny := (tex != null)
	if tex == null:
		tex = _resolve_base_texture(sp_id)
		if is_shiny:
			mat = ShinyVisuals.make_shiny_material_2d(sp_id)
	var plate_mat := LegendaryFormManager.make_arceus_plate_material_2d(mon)
	if plate_mat != null:
		mat = plate_mat
	var u_vis := {
		"texture": tex,
		"material": mat,
		"arceus_plate_shader": plate_mat != null,
		"is_custom_sprite": used_dedicated_shiny,
		"source_path": ShinyVisuals.get_shiny_sprite_path(sp_id) if used_dedicated_shiny else sp_id,
		"variant": "",
		"variant_index": 0,
		"sprite_key": "base:shiny" if is_shiny else "base:default",
	}
	_apply_visual_dict(target_node, u_vis, is_shiny and (not used_dedicated_shiny) and mat == null)
	return u_vis


static func has_custom_fusion_sprite(
	head_ref: Variant,
	body_ref: Variant,
	alt_suffix: String = "",
	variant: String = VARIANT_BADASS
) -> bool:
	return not PortedDexLoader.resolve_fusion_sprite_path(head_ref, body_ref, alt_suffix, variant, 0).is_empty()


static func _resolve_base_texture(species_ref: Variant) -> Texture2D:
	var slug := str(species_ref).strip_edges().to_lower()
	if slug.is_valid_int():
		var mapped := PortedDexLoader.get_species_id_for_dex(int(slug))
		if not mapped.is_empty():
			slug = mapped
	# Prefer curated standalone cutouts (e.g., grounded resting Groudon / Kyurem & custom Mesozoic sprites)
	var standalone := BW2SpriteAtlas.resolve_standalone_species_path(slug)
	if not standalone.is_empty():
		var stex := BW2SpriteAtlas.load_tex(standalone)
		if stex != null:
			return stex
	# Universal Infinite Fusion Sprite Manifest via SpriteRegistry
	if SpriteRegistry.has_manifest_entry(slug):
		var sr_tex := SpriteRegistry.get_battle_sprite(slug, 0, false)
		if sr_tex != null:
			return sr_tex
	var ported_tex: Texture2D = PortedDexLoader.get_base_sprite(species_ref)
	if ported_tex != null:
		return ported_tex
	return BW2SpriteAtlas.get_species_texture(slug)


static func _resolve_species_primary_color(species_ref: Variant) -> Color:
	var slug := str(species_ref).strip_edges().to_lower()
	if slug.is_valid_int():
		var mapped := PortedDexLoader.get_species_id_for_dex(int(slug))
		if not mapped.is_empty():
			slug = mapped
	var gs := _get_game_state()
	var sp_data: Dictionary = gs.call("get_species_data", slug) if (gs != null and gs.has_method("get_species_data")) else {}
	var types_raw: Variant = sp_data.get("types", ["Normal"])
	if types_raw is Array and not (types_raw as Array).is_empty():
		var t0 := str((types_raw as Array)[0]).strip_edges()
		if MoveDatabase.TYPE_COLORS.has(t0):
			return MoveDatabase.TYPE_COLORS[t0] as Color
		if MoveDatabase.TYPE_COLORS.has(t0.to_lower()):
			return MoveDatabase.TYPE_COLORS[t0.to_lower()] as Color
		if ELEMENT_COLOR_RAMPS.has(t0.to_lower()):
			return (ELEMENT_COLOR_RAMPS[t0.to_lower()] as Array)[2] as Color
	return Color(0.84, 0.84, 0.78)


static func _resolve_species_secondary_color(species_ref: Variant, fallback: Color) -> Color:
	var slug := str(species_ref).strip_edges().to_lower()
	if slug.is_valid_int():
		var mapped := PortedDexLoader.get_species_id_for_dex(int(slug))
		if not mapped.is_empty():
			slug = mapped
	var gs := _get_game_state()
	var sp_data: Dictionary = gs.call("get_species_data", slug) if (gs != null and gs.has_method("get_species_data")) else {}
	var types_raw: Variant = sp_data.get("types", [])
	if types_raw is Array and (types_raw as Array).size() > 1:
		var t1 := str((types_raw as Array)[1])
		if MoveDatabase.TYPE_COLORS.has(t1):
			return MoveDatabase.TYPE_COLORS[t1] as Color
	return fallback.darkened(0.25)
