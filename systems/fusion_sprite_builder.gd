class_name FusionSpriteBuilder
extends RefCounted

const Supplement := preload("res://systems/sprite_supplement.gd")
const MythArt := preload("res://systems/myth_sprite_art.gd")
const FossilArt := preload("res://systems/jurassic_fusion_art.gd")

static func is_jurassic_pair(head: Variant, body: Variant) -> bool:
	return FossilArt.supports(_normalize_species_slug(head), _normalize_species_slug(body))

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
	"terrabreon":  { "head_rect": Rect2i(8, 13, 42, 42),  "attach": Vector2i(32, 38), "erase_r": Vector2i(23, 24), "scale": 0.94 },
	"aerobreon":   { "head_rect": Rect2i(28, 17, 21, 24), "attach": Vector2i(39, 32), "erase_r": Vector2i(13, 13), "scale": 1.06 },
	"psibreon":    { "head_rect": Rect2i(12, 10, 32, 34), "attach": Vector2i(28, 27), "erase_r": Vector2i(14, 15), "scale": 0.96 },
	"chitinbreon": { "head_rect": Rect2i(10, 14, 34, 27), "attach": Vector2i(27, 28), "erase_r": Vector2i(15, 13), "scale": 0.96 },
	"lithobreon":  { "head_rect": Rect2i(6, 33, 33, 38),  "attach": Vector2i(23, 55), "erase_r": Vector2i(15, 15), "scale": 0.94 },
	"spectbreon":  { "head_rect": Rect2i(6, 14, 38, 32),  "attach": Vector2i(24, 30), "erase_r": Vector2i(16, 14), "scale": 0.96 },
	"dracobreon":  { "head_rect": Rect2i(10, 14, 38, 32), "attach": Vector2i(28, 30), "erase_r": Vector2i(17, 14), "scale": 0.96 },
	"umbrabreon":  { "head_rect": Rect2i(6, 12, 36, 34),  "attach": Vector2i(24, 29), "erase_r": Vector2i(16, 15), "scale": 0.96 },
	"ferrobreon":  { "head_rect": Rect2i(6, 14, 38, 32),  "attach": Vector2i(25, 30), "erase_r": Vector2i(17, 14), "scale": 0.96 },
	"sylphbreon":  { "head_rect": Rect2i(27, 13, 21, 24), "attach": Vector2i(39, 30), "erase_r": Vector2i(13, 13), "scale": 1.08 },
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
	return MythArt.info(_normalize_species_slug(head_ref),_normalize_species_slug(body_ref))


static func build_reversed_pair(head_ref: Variant, body_ref: Variant) -> Dictionary:
	return {
		"head_id": body_ref,
		"body_id": head_ref,
	}


static func get_available_variants(head_ref: Variant, body_ref: Variant) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	if is_jurassic_pair(head_ref, body_ref):
		var theme := get_reference_theme_info(head_ref, body_ref)
		for style in [VARIANT_BADASS, VARIANT_REFERENCE]:
			slots.append({
				"variant": style, "index": 0, "is_custom": false,
				"path": "procedural_%s_shader" % style,
				"label": "APEX • RAZORBACK" if style == VARIANT_BADASS else "MYTH • %s" % theme["label"],
			})
		return slots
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


static func key_for_variant(head: String, body: String, variant: String, index: int) -> String:
	if is_jurassic_pair(head, body):
		return "procedural_" + variant
	if variant == VARIANT_BADASS and SpriteRegistry.has_manifest_entry(head + "." + body):
		return "if_alt:%d" % index
	for slot in get_available_variants(head, body):
		if slot.variant == variant and slot.index == index and slot.is_custom:
			return "%s:%d" % [variant, index]
	return "procedural_" + variant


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
	if is_jurassic_pair(head_ref, body_ref):
		return _build_procedural_fusion_visual(head_ref, body_ref, is_shiny, clean_var)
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

	# For recipes without imported art, keep the fossil sovereign's authored
	# silhouette, or combine a body, another parent's palette and a third crest.
	var base_tex: Texture2D = null
	if canon_tri == "fossil_tricore_sovereign":
		base_tex = BW2SpriteAtlas.load_tex("res://assets/sprites/fossil_tricore_sovereign.png")
	if base_tex == null and species_refs.size() == 3:
		var identity := ".".join(species_refs)
		var crest := MythArt.theme(str(species_refs[0]),"core/"+identity)
		base_tex = MythArt.draw(_resolve_base_texture(species_refs[0]), "core/" + identity, crest, [col_b, col_a, col_c])
	if base_tex == null and not species_refs.is_empty():
		base_tex = _resolve_base_texture(species_refs[0])

	var mat: ShaderMaterial = null
	if unstable:
		mat = ShaderMaterial.new()
		mat.shader = _get_tricore_shader()
		mat.set_shader_parameter("core_color_a", col_a)
		mat.set_shader_parameter("core_color_b", col_b)
		mat.set_shader_parameter("core_color_c", col_c)
		mat.set_shader_parameter("unstable_mode", 1.0)
		mat.set_shader_parameter("shiny_boost", 1.0 if is_shiny else 0.0)
	elif is_shiny and not species_refs.is_empty():
		mat = ShinyVisuals.make_shiny_material_2d(str(species_refs[0]))

	return {
		"texture": base_tex,
		"material": mat,
		"is_custom_sprite": false,
		"is_triple": true,
		"source_path": "procedural_tricore_shader" if unstable else "tricore_apex",
		"variant": VARIANT_BADASS,
		"variant_index": 0,
		"sprite_key": "triple:0",
		"available_count": maxi(2, custom_paths.size() + 1),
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


static func get_available_sprites(creature: Dictionary, include_aliases: bool = false) -> Array[Dictionary]:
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
		if options.is_empty():
			options.append({"key":"triple:0", "label":"TRI-CORE", "category":"BADASS", "texture_path":"", "artist":"Amber Epoch"})
		if triple_ids.size() == 3:
			Supplement.add(options, triple_ids)
			var myth := MythArt.theme(str(triple_ids[2]), ".".join(triple_ids))
			options.append({"key":"procedural_tricore", "label":myth, "category":"REFERENCE", "texture_path":"", "artist":"Amber Epoch"})
		return options if include_aliases else _unique_paths(options)

	if bool(creature.get("is_fused", false)):
		var h_id := str(creature.get("head_species_id", creature.get("head_id", ""))).strip_edges().to_lower()
		var b_id := str(creature.get("body_species_id", creature.get("body_id", ""))).strip_edges().to_lower()

		var local_pair := is_jurassic_pair(h_id, b_id)
		if local_pair:
			for slot in get_available_variants(h_id, b_id):
				options.append({
					"key": "procedural_%s" % slot.variant, "label": slot.label,
					"category": str(slot.variant).to_upper(), "texture_path": "", "artist": "Amber Epoch",
				})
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

		Supplement.add(options, [h_id,b_id])
		if local_pair:
			# Keep additional artist choices after the two local slots.
			return options if include_aliases else _unique_paths(options)
		# Keep all imported choices and supply the two local treatments.
		options.append({
			"key": "procedural_badass",
			"label": "APEX",
			"category": "PROCEDURAL",
			"texture_path": "",
			"artist": "Procedural Apex",
		})
		options.append({
			"key": "procedural_reference",
			"label": str(get_reference_theme_info(h_id, b_id).get("label", "Tribute")),
			"category": "REFERENCE",
			"texture_path": "",
			"artist": "Amber Epoch",
		})
		return options if include_aliases else _unique_paths(options)

	# Unfused creature: default base sprite + any extra <species_id>_*.png alt skins
	var sp_id := str(creature.get("species_id", "kindlony")).strip_edges().to_lower()
	var base_path := BW2SpriteAtlas.resolve_standalone_species_path(sp_id)
	if base_path.is_empty():
		base_path = PortedDexLoader.resolve_base_sprite_path(sp_id)
	options.append({
		"key": "base:default",
		"label": "DEFAULT",
		"category": "BADASS",
		"texture_path": base_path,
		"artist": PortedDexLoader.get_manifest_sprite_artist(base_path) if not base_path.is_empty() else "",
	})
	var alts := PortedDexLoader.resolve_unfused_alt_sprites(sp_id)
	var seen := {}
	if not alts.is_empty():
		var main := _resolve_base_texture(sp_id)
		if main:
			seen[hash(main.get_image().get_data())] = true
	for alt_opt in alts:
		var suffix := str(alt_opt.key).trim_prefix("alt:")
		if not ("back" in suffix or "shiny" in suffix or "icon" in suffix):
			var alt := PortedDexLoader.get_texture_cached(alt_opt.texture_path)
			if alt == null:
				continue
			var digest := hash(alt.get_image().get_data())
			if not seen.has(digest):
				seen[digest] = true
				options.append(alt_opt)
	options = _unique_paths(options)
	var needs_reference := options.size() < 3
	Supplement.add(options, [sp_id])
	if needs_reference:
		var pose := Supplement.pose(sp_id)
		if not pose.is_empty():
			options.append({"key":"base:myth", "label":pose[0], "category":"REFERENCE", "texture_path":pose[1], "artist":pose[2]})
		else:
			options.append({"key":"base:myth", "label":MythArt.theme(sp_id, sp_id), "category":"REFERENCE", "texture_path":"", "artist":"Amber Epoch"})
	return options


# Manifest aliases share paths. Keep the first credit and do not renumber saved keys.
static func _unique_paths(options: Array[Dictionary]) -> Array[Dictionary]:
	var paths := {}
	var unique: Array[Dictionary] = []
	for opt in options:
		var path := str(opt.get("texture_path", "")).to_lower()
		if not path.is_empty():
			if paths.has(path):
				continue
			paths[path] = true
		unique.append(opt)
	return unique


static func option_index(mon: Dictionary, options: Array[Dictionary]) -> int:
	var key := resolve_effective_sprite_key(mon)
	if key.is_empty():
		return clampi(SpriteRegistry.get_creature_alt_index(mon), 0, maxi(0, options.size() - 1))
	for i in options.size():
		if options[i].key == key:
			return i
	# Legacy selections may refer to a different manifest key for the same file.
	for alias in get_available_sprites(mon, true):
		if alias.key != key or str(alias.texture_path).is_empty():
			continue
		for i in options.size():
			if options[i].texture_path == alias.texture_path:
				return i
	return 0


static func resolve_effective_sprite_key(mon: Dictionary) -> String:
	var key := _saved_sprite_key(mon)
	if not key.is_empty() and bool(mon.get("is_fused", false)) and not bool(mon.get("is_triple_fused", false)):
		if is_jurassic_pair(mon.get("head_species_id", mon.get("head_id", "")), mon.get("body_species_id", mon.get("body_id", ""))):
			if key.begins_with("if_alt:") or key.begins_with("pack:") or key.begins_with("alt:") or key.begins_with("badass:") or key.begins_with("reference:"):
				return key
			return "procedural_reference" if key.contains("reference") else "procedural_badass"
	return key


static func _saved_sprite_key(mon: Dictionary) -> String:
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

	if opt_key.begins_with("pack:"):
		var ids := [creature.get("species_id", "")]
		if creature.get("is_triple_fused", false):
			ids = creature.get("triple_species_ids", [])
		elif creature.get("is_fused", false):
			ids = [creature.get("head_species_id", creature.get("head_id","")), creature.get("body_species_id", creature.get("body_id",""))]
		var packed := Supplement.fetch(opt_key, ids)
		if packed:
			var entry := {"texture":packed, "sprite_key":opt_key, "source_path":opt_key, "is_custom_sprite":true,
				"variant":VARIANT_REFERENCE if Supplement.by_key[opt_key][1][2] else VARIANT_BADASS,
				"material": ShinyVisuals.make_shiny_material_2d("_".join(ids)) if is_shiny else null}
			_apply_visual_dict(target_node,entry,is_shiny)
			return entry
		opt_key = ""

	if opt_key.begins_with("if_alt:"):
		var ai_str := opt_key.get_slice(":", 1)
		var ai := maxi(0, int(ai_str)) if ai_str.is_valid_int() else 0
		if target_node == null:
			var registered := SpriteRegistry.get_battle_sprite(SpriteRegistry.resolve_creature_key(creature), ai, is_shiny)
			if registered != null:
				return {"texture":registered, "sprite_key":opt_key}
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
		if opt_key == "procedural_tricore" and t_ids.size() == 3:
			var p_vis := build_triple_fusion_visual(t_ids, false, 0, unstable)
			var identity := ".".join(t_ids)
			var myth := MythArt.theme(str(t_ids[2]), identity)
			var donor: Texture2D = p_vis.texture
			if p_vis.source_path in ["procedural_tricore_shader", "tricore_apex"] and TriCoreRegistry.resolve_triple_fusion_id(t_ids) != "fossil_tricore_sovereign":
				# Do not stack a second set of crests on the local apex artwork.
				donor = _resolve_base_texture(t_ids[0])
			p_vis.texture = MythArt.draw(donor, identity, myth)
			p_vis.material = ShinyVisuals.make_shiny_material_2d(str(t_ids[0])) if is_shiny else null
			p_vis.source_path = "myth/" + myth
			p_vis.variant = VARIANT_REFERENCE
			p_vis.sprite_key = opt_key
			_apply_visual_dict(target_node, p_vis, is_shiny)
			return p_vis
		if not tex_path.is_empty():
			var custom_tex: Texture2D = ResourceLoader.load(tex_path) as Texture2D if ResourceLoader.exists(tex_path) else PortedDexLoader.get_texture_cached(tex_path)
			if custom_tex != null:
				var if_ent_o := TriCoreRegistry.find_if_triple_entry_for_parents(t_ids)
				var sp_key_o := str(if_ent_o.get("species_id", str(t_ids[0]) if not t_ids.is_empty() else "triple"))
				var ded_sh_o := false
				if is_shiny and not if_ent_o.is_empty() and opt_key.begins_with("if_triple:"):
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
	var effective_id := LegendaryFormManager.resolve_effective_visual_species_id(creature)
	if effective_id.is_empty():
		effective_id = sp_id
	var tex: Texture2D = ShinyVisuals.load_dedicated_shiny_texture(effective_id) if is_shiny and opt_key == "base:default" else null
	var used_dedicated_shiny := (tex != null)
	if opt_key == "base:myth":
		var pose := Supplement.pose(sp_id)
		if not pose.is_empty():
			tex = PortedDexLoader.get_texture_cached(pose[1])
		if not tex:
			tex = MythArt.draw(_resolve_base_texture(effective_id), effective_id, MythArt.theme(sp_id, sp_id))
	elif opt_key == "base:default" and tex == null:
		tex = _resolve_base_texture(effective_id)
	elif tex == null and not tex_path.is_empty():
		tex = PortedDexLoader.get_texture_cached(tex_path)
	if tex == null:
		tex = _resolve_base_texture(sp_id)
	var u_sh_mat: ShaderMaterial = ShinyVisuals.make_shiny_material_2d(sp_id) if (is_shiny and not used_dedicated_shiny) else null
	if opt_key == "base:default":
		var plate := LegendaryFormManager.make_arceus_plate_material_2d(creature)
		if plate:
			u_sh_mat = plate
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
		"_normal", "_attack", "_defense", "_speed",
		"_mega_x", "_mega_y", "_mega", "_primal",
		"_galar", "_black", "_white",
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
	# Auto-detect the real head centroid inside the upper 42% of the opaque creature so centered
	# humanoids/birds/monoliths and left-facing quadrupeds/raptors BOTH anchor accurately!
	var top_h := maxi(10, int(roundf(float(bb.size.y) * 0.42)))
	var top_y1 := mini(h, bb.position.y + top_h)
	var sum_x := 0.0
	var cnt := 0
	var t_min_x := w
	var t_max_x := -1
	for y in range(bb.position.y, top_y1):
		for x in range(bb.position.x, mini(w, bb.end.x)):
			if img.get_pixel(x, y).a8 >= 128:
				sum_x += float(x)
				cnt += 1
				if x < t_min_x: t_min_x = x
				if x > t_max_x: t_max_x = x
	var hw := maxi(14, int(roundf(float(bb.size.x) * 0.46)))
	var hh := maxi(14, int(roundf(float(bb.size.y) * 0.44)))
	var hx0 := bb.position.x
	if cnt > 12 and t_max_x >= t_min_x:
		var top_cx := sum_x / float(cnt)
		var bb_cx := float(bb.position.x) + float(bb.size.x) * 0.5
		if absf(top_cx - bb_cx) < float(bb.size.x) * 0.16:
			# Centered upright/winged/monolith sprite: center head rect around real top centroid!
			hw = clampi(t_max_x - t_min_x + 4, 16, maxi(18, int(roundf(float(bb.size.x) * 0.54))))
			hx0 = clampi(int(roundf(top_cx)) - hw / 2, 0, maxi(0, w - hw))
		else:
			hx0 = clampi(t_min_x - 1, 0, maxi(0, w - hw))
	var hr := Rect2i(hx0, bb.position.y, mini(hw, w - hx0), mini(hh, h - bb.position.y))
	return {
		"head_rect": hr,
		"attach": Vector2i(hr.position.x + hr.size.x / 2, hr.position.y + hr.size.y / 2),
		"erase_r": Vector2i(maxi(8, hr.size.x / 2 - 1), maxi(8, hr.size.y / 2 - 1)),
		"scale": 0.96,
	}


static func _extract_head_quantile_palette(head_img: Image, hr: Rect2i, h_mask: PackedByteArray, hm_w: int, fallback_ramp: Array) -> Dictionary:
	## Extracts a TRUE 6-stop artist-painted skin palette directly from the grafted Head pixels
	## (plus Head's distinct secondary accent color) so Body remapping matches the Head's EXACT
	## painted colors, brightness, and contrast with ZERO color cliff at the neck!
	var c0: Color = fallback_ramp[0] as Color
	var c1: Color = fallback_ramp[1] as Color
	var c2: Color = fallback_ramp[2] as Color
	var c_acc_fb: Color = fallback_ramp[3] as Color
	var default_stops: Array[Color] = [
		c0,
		c0.lerp(c1, 0.52),
		c1,
		c1.lerp(c2, 0.45),
		c2,
		c2.lerp(Color(1.0, 1.0, 1.0, 1.0), 0.22),
	]
	if head_img == null or head_img.is_empty():
		return { "stops": default_stops, "accent": c_acc_fb, "dom_hue": 0.0, "has_hue": false }

	var iw := head_img.get_width()
	var ih := head_img.get_height()
	var all_px: Array[Dictionary] = []
	var hx_sum := 0.0
	var hy_sum := 0.0
	var h_cnt := 0

	# First sample strictly inside the connected Head component so tail/wing colors don't pollute skin match
	for ly in range(hr.size.y):
		var sy := hr.position.y + ly
		if sy < 0 or sy >= ih:
			continue
		for lx in range(hr.size.x):
			if h_mask[ly * hm_w + lx] == 0:
				continue
			var sx := hr.position.x + lx
			if sx < 0 or sx >= iw:
				continue
			var px := head_img.get_pixel(sx, sy)
			if px.a8 < 180:
				continue
			var lum := px.r * 0.299 + px.g * 0.587 + px.b * 0.114
			if lum < 0.14 or (lum > 0.96 and px.s < 0.08):
				continue
			all_px.append({ "lum": lum, "col": Color(px.r, px.g, px.b, 1.0), "sat": px.s, "hue": px.h })
			if px.s > 0.16:
				var ang := px.h * TAU
				hx_sum += cos(ang)
				hy_sum += sin(ang)
				h_cnt += 1

	# If head is tiny (< 32 skin pixels), augment from full head_img
	if all_px.size() < 32:
		for y in range(0, ih, 2):
			for x in range(0, iw, 2):
				var px := head_img.get_pixel(x, y)
				if px.a8 < 180:
					continue
				var lum := px.r * 0.299 + px.g * 0.587 + px.b * 0.114
				if lum < 0.14 or (lum > 0.96 and px.s < 0.08):
					continue
				all_px.append({ "lum": lum, "col": Color(px.r, px.g, px.b, 1.0), "sat": px.s, "hue": px.h })
				if px.s > 0.16:
					var ang := px.h * TAU
					hx_sum += cos(ang)
					hy_sum += sin(ang)
					h_cnt += 1

	if all_px.size() < 12:
		return { "stops": default_stops, "accent": c_acc_fb, "dom_hue": 0.0, "has_hue": false }

	# Use a 12-bin hue histogram so complementary dual-tone heads (e.g. purple+green Venobreon,
	# blue+orange Pyrovolteon) NEVER cancel out into muddy grey!
	var hue_bins := PackedInt32Array()
	hue_bins.resize(12)
	hue_bins.fill(0)
	var sat_total := 0
	for item in all_px:
		var sat: float = float(item["sat"])
		if sat > 0.18:
			var hb := clampi(int(floorf(fposmod(float(item["hue"]), 1.0) * 12.0)), 0, 11)
			hue_bins[hb] += 1
			sat_total += 1

	var has_hue := sat_total >= 12
	var dom_bin := 0
	var dom_bin_cnt := -1
	for bi in range(12):
		# 3-bin smooth window (wrapping modulo 12) finds true dominant color peak cleanly
		var wcnt := hue_bins[(bi + 11) % 12] + hue_bins[bi] * 2 + hue_bins[(bi + 1) % 12]
		if wcnt > dom_bin_cnt:
			dom_bin_cnt = wcnt
			dom_bin = bi
	var dom_hue := (float(dom_bin) + 0.5) / 12.0

	# Find the strongest DISTINCT secondary hue cluster (at least 2 bins = 60 deg away, >= 6 supporting pixels!)
	# so 1-pixel red tongue/eye specks NEVER hijack Body's secondary stripes/moons!
	var sec_bin := -1
	var sec_bin_cnt := 5
	if has_hue:
		for bi in range(12):
			var dist_b := mini(absi(bi - dom_bin), 12 - absi(bi - dom_bin))
			if dist_b < 2:
				continue
			var wcnt := hue_bins[(bi + 11) % 12] + hue_bins[bi] * 2 + hue_bins[(bi + 1) % 12]
			if wcnt > sec_bin_cnt:
				sec_bin_cnt = wcnt
				sec_bin = bi

	# Separate primary skin pixels (matching dominant hue cluster or neutral armor/ice/bone) from secondary cluster!
	var skin_px: Array[Dictionary] = []
	var sec_px: Array[Dictionary] = []
	for item in all_px:
		var sat: float = float(item["sat"])
		var hue: float = float(item["hue"])
		var hb := clampi(int(floorf(fposmod(hue, 1.0) * 12.0)), 0, 11)
		var dist_dom := mini(absi(hb - dom_bin), 12 - absi(hb - dom_bin))
		if has_hue and sat > 0.22 and dist_dom >= 2:
			sec_px.append(item)
		else:
			skin_px.append(item)

	if skin_px.size() < 14:
		skin_px = all_px

	# Pick Head's true vibrant secondary accent from the supported secondary hue cluster (or full head_img fallback!)
	var best_acc: Color = c_acc_fb
	var best_acc_score := -1.0
	var acc_pool: Array[Dictionary] = []
	if sec_bin >= 0:
		for item in sec_px:
			var hb := clampi(int(floorf(fposmod(float(item["hue"]), 1.0) * 12.0)), 0, 11)
			if mini(absi(hb - sec_bin), 12 - absi(hb - sec_bin)) <= 1:
				acc_pool.append(item)
	if acc_pool.size() < 6:
		# Scan full head_img for well-supported secondary hue cluster (e.g., Pyrobreon flames, Voltabreon bolts)
		var full_bins := PackedInt32Array()
		full_bins.resize(12)
		full_bins.fill(0)
		var full_cand: Array[Dictionary] = []
		for y in range(0, ih, 2):
			for x in range(0, iw, 2):
				var px := head_img.get_pixel(x, y)
				if px.a8 < 180: continue
				var lum := px.r * 0.299 + px.g * 0.587 + px.b * 0.114
				if lum < 0.26 or lum > 0.93 or px.s < 0.28: continue
				var hb := clampi(int(floorf(fposmod(px.h, 1.0) * 12.0)), 0, 11)
				if not has_hue or mini(absi(hb - dom_bin), 12 - absi(hb - dom_bin)) >= 2:
					full_bins[hb] += 1
					full_cand.append({ "lum": lum, "col": Color(px.r, px.g, px.b, 1.0), "sat": px.s, "hb": hb })
		var f_sec_bin := -1
		var f_sec_cnt := 4
		for bi in range(12):
			var wc := full_bins[(bi + 11) % 12] + full_bins[bi] * 2 + full_bins[(bi + 1) % 12]
			if wc > f_sec_cnt:
				f_sec_cnt = wc
				f_sec_bin = bi
		if f_sec_bin >= 0:
			for item in full_cand:
				if mini(absi(int(item["hb"]) - f_sec_bin), 12 - absi(int(item["hb"]) - f_sec_bin)) <= 1:
					acc_pool.append(item)

	for item in acc_pool:
		var sat: float = float(item["sat"])
		var lum: float = float(item["lum"])
		var sc := sat * 1.4 + lum * 0.45
		if lum > 0.28 and lum < 0.92 and sc > best_acc_score:
			best_acc_score = sc
			best_acc = item["col"] as Color

	skin_px.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["lum"]) < float(b["lum"]))
	var n := skin_px.size()
	var quant_pts: Array[float] = [0.08, 0.24, 0.42, 0.60, 0.78, 0.92]
	var stops: Array[Color] = []
	for q in quant_pts:
		# Pick the exact median-chroma pixel near each quantile (no cross-hue averaging -> zero grey washout!)
		var ci := clampi(int(float(n - 1) * q), 0, n - 1)
		var base_c: Color = skin_px[ci]["col"] as Color
		var lo := maxi(0, ci - 1)
		var hi := mini(n - 1, ci + 1)
		var r_s := 0.0
		var g_s := 0.0
		var b_s := 0.0
		var cnt_s := 0.0
		for k in range(lo, hi + 1):
			var kc: Color = skin_px[k]["col"] as Color
			var dh_k := absf(kc.h - base_c.h)
			if dh_k > 0.5:
				dh_k = 1.0 - dh_k
			if dh_k <= 0.10 or kc.s < 0.16:
				r_s += kc.r; g_s += kc.g; b_s += kc.b; cnt_s += 1.0
		if cnt_s > 0.0:
			stops.append(Color(r_s / cnt_s, g_s / cnt_s, b_s / cnt_s, 1.0))
		else:
			stops.append(base_c)

	# Guarantee clean shadow depth on stop 0 while staying 100% faithful to Head's real painted hue & brightness!
	var s0_lum := stops[0].r * 0.299 + stops[0].g * 0.587 + stops[0].b * 0.114
	if s0_lum > 0.34:
		stops[0] = stops[0].darkened(clampf((s0_lum - 0.28) / maxf(0.1, s0_lum), 0.18, 0.46))

	return { "stops": stops, "accent": best_acc, "dom_hue": dom_hue, "has_hue": has_hue }


static func _sample_stops_color(stops: Array[Color], t: float) -> Color:
	var tc := clampf(t, 0.0, 1.0)
	var fidx := tc * float(stops.size() - 1)
	var i0 := clampi(int(floorf(fidx)), 0, stops.size() - 1)
	var i1 := clampi(i0 + 1, 0, stops.size() - 1)
	var frac := fidx - float(i0)
	return stops[i0].lerp(stops[i1], frac)


static func _build_body_cdf_and_hue(img: Image, bb: Rect2i) -> Dictionary:
	## Computes Body's exact 256-bin empirical luminance CDF so dark obsidian bodies AND bright
	## snow-white bodies BOTH transfer 1-to-1 onto Head's exact painted skin brightness quantiles!
	var hist := PackedInt32Array()
	hist.resize(256)
	hist.fill(0)
	var total := 0
	var hx_sum := 0.0
	var hy_sum := 0.0
	var h_cnt := 0
	var w := img.get_width()
	var h := img.get_height()
	for y in range(bb.position.y, mini(h, bb.end.y)):
		for x in range(bb.position.x, mini(w, bb.end.x)):
			var px := img.get_pixel(x, y)
			if px.a8 < 128:
				continue
			var lum := px.r * 0.299 + px.g * 0.587 + px.b * 0.114
			if lum >= 0.14:
				var bin := clampi(int(roundf(lum * 255.0)), 0, 255)
				hist[bin] += 1
				total += 1
				if px.s > 0.16:
					var ang := px.h * TAU
					hx_sum += cos(ang)
					hy_sum += sin(ang)
					h_cnt += 1
	var cdf := PackedFloat32Array()
	cdf.resize(256)
	var p05 := 0.18
	var p95 := 0.88
	var found_p05 := false
	var found_p95 := false
	if total > 0:
		var acc := 0
		for i in range(256):
			acc += hist[i]
			var q := float(acc) / float(total)
			cdf[i] = q
			if not found_p05 and q >= 0.05:
				p05 = float(i) / 255.0
				found_p05 = true
			if not found_p95 and q >= 0.95:
				p95 = float(i) / 255.0
				found_p95 = true
	else:
		for i in range(256):
			cdf[i] = float(i) / 255.0
	if p95 <= p05 + 0.08:
		p05 = 0.16
		p95 = 0.88
	var dom_hue := fposmod(atan2(hy_sum, hx_sum) / TAU, 1.0) if h_cnt > 8 else 0.0
	return { "cdf": cdf, "p05": p05, "p95": p95, "dom_hue": dom_hue, "has_hue": h_cnt > 8 }


static func _remap_body_pixel_v4(px: Color, skin_stops: Array[Color], head_acc: Color, body_stats: Dictionary, is_shiny: bool) -> Color:
	var lum := px.r * 0.299 + px.g * 0.587 + px.b * 0.114
	var c_deep: Color = skin_stops[0]
	# Crisp dark pixel-art outlines & deep anatomical shadow creases tinted cleanly to match Head's ink!
	if lum < 0.14:
		var ol_t := clampf(lum / 0.14, 0.0, 1.0)
		var c_ol := c_deep.darkened(0.68).lerp(c_deep.darkened(0.28), ol_t)
		return Color(c_ol.r, c_ol.g, c_ol.b, px.a)

	# Preserve crisp white eye speculars, sclera, and teeth glints so intact faces stay lively & expressive!
	if lum > 0.90 and px.s < 0.12:
		return Color(px.r, px.g, px.b, px.a)

	var cdf: PackedFloat32Array = body_stats["cdf"] as PackedFloat32Array
	var bin := clampi(int(roundf(lum * 255.0)), 0, 255)
	var q_cdf := cdf[bin]
	var p05 := float(body_stats.get("p05", 0.18))
	var p95 := float(body_stats.get("p95", 0.88))
	var q_lin := clampf((lum - p05) / maxf(0.14, p95 - p05), 0.0, 1.0)
	# 72% exact empirical CDF match + 28% robust percentile-linear = 1-to-1 Head↔Body brightness/contrast harmony!
	var t_val := clampf(lerpf(q_cdf, q_lin, 0.28), 0.0, 1.0)
	# Subtle 6-band pixel-art shading quantization keeps muscle/scale facets super crisp!
	var t_q := lerpf(t_val, floorf(t_val * 5.0 + 0.5) / 5.0, 0.24)

	# Genuine secondary color zones on Body (dorsal flames, belly, crystals, stripes, gems) receive
	# a vibrant harmonized Head-accent ↔ Body-secondary palette!
	var is_secondary := false
	if bool(body_stats.get("has_hue", false)) and px.s > 0.25 and lum > 0.24:
		var dh := absf(px.h - float(body_stats.get("dom_hue", 0.0)))
		if dh > 0.5:
			dh = 1.0 - dh
		is_secondary = dh > 0.12

	var out_col: Color
	if is_secondary:
		var dual_acc := head_acc.lerp(Color(px.r, px.g, px.b, 1.0), 0.36)
		var acc_dark := dual_acc.darkened(0.42).lerp(c_deep, 0.28)
		var acc_hi := Color(minf(1.0, dual_acc.r * 1.24 + 0.06), minf(1.0, dual_acc.g * 1.24 + 0.06), minf(1.0, dual_acc.b * 1.24 + 0.06), 1.0)
		out_col = acc_dark.lerp(dual_acc, t_q / 0.62) if t_q < 0.62 else dual_acc.lerp(acc_hi, (t_q - 0.62) / 0.38)
	else:
		out_col = _sample_stops_color(skin_stops, t_q)

	if is_shiny:
		out_col = out_col.lerp(Color("#FFE872"), 0.26)
	return Color(out_col.r, out_col.g, out_col.b, px.a)


static func _measure_body_torso_width(img: Image, neck_y: int, b_bb: Rect2i) -> float:
	## Measures Body's actual chest/torso width just below the neck so grafted heads scale naturally
	## to the real torso instead of turning into bobbleheads when Body has wide frills/wings!
	var w := img.get_width()
	var h := img.get_height()
	var widths: Array[float] = []
	for dy: int in [5, 9, 13, 17]:
		var y := clampi(neck_y + dy, b_bb.position.y, mini(h - 1, b_bb.end.y - 1))
		var min_x := w
		var max_x := -1
		for x in range(b_bb.position.x, mini(w, b_bb.end.x)):
			if img.get_pixel(x, y).a8 >= 128:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
		if max_x >= min_x:
			widths.append(float(max_x - min_x + 1))
	if widths.is_empty():
		return float(b_bb.size.x) * 0.45
	widths.sort()
	return widths[widths.size() / 2]


static func _sculpt_organic_neck_collar(out_img: Image, head_layer: Image, dst_x0: int, dst_y0: int, dst_w: int, dst_h: int, neck_socket: Vector2i, is_centered_body: bool, skin_stops: Array[Color], is_shiny: bool) -> void:
	## Connects Head's ACTUAL lower-jaw and nape/occiput base pixels solidly into Body's surviving
	## upper chest & shoulder pixels with a smoothly shaded tapered organic collar (zero notch, zero gap!).
	var bw := out_img.get_width()
	var bh := out_img.get_height()
	# Scan lower 35% of head_layer to locate the true horizontal base span of Head's neck
	var base_y0 := clampi(dst_y0 + int(float(dst_h) * 0.60), 0, bh - 1)
	var base_y1 := clampi(dst_y0 + dst_h, 0, bh)
	var h_min_x := bw
	var h_max_x := -1
	var h_base_y_sum := 0.0
	var h_base_cnt := 0
	for y in range(base_y0, base_y1):
		for x in range(maxi(0, dst_x0), mini(bw, dst_x0 + dst_w)):
			if head_layer.get_pixel(x, y).a8 >= 128:
				if x < h_min_x: h_min_x = x
				if x > h_max_x: h_max_x = x
				h_base_y_sum += float(y)
				h_base_cnt += 1
	var p_head: Vector2
	var base_span := float(dst_w) * 0.48
	if h_base_cnt > 4 and h_max_x >= h_min_x:
		var h_cx := lerpf(float(h_min_x), float(h_max_x), 0.50 if is_centered_body else 0.62)
		p_head = Vector2(h_cx, h_base_y_sum / float(h_base_cnt))
		base_span = float(h_max_x - h_min_x + 1)
	else:
		p_head = Vector2(float(dst_x0) + float(dst_w) * (0.50 if is_centered_body else 0.62), float(dst_y0) + float(dst_h) * 0.72)

	var p_body := Vector2(float(neck_socket.x), float(neck_socket.y))
	var r_head := clampf(base_span * 0.34, 3.6, 8.2)
	var r_body := clampf(r_head * 1.24, 4.4, 10.2)
	var seg := p_body - p_head
	var seg_len2 := maxf(0.001, seg.length_squared())
	var min_x := maxi(1, int(floorf(minf(p_head.x, p_body.x) - r_body - 2.0)))
	var max_x := mini(bw - 2, int(ceilf(maxf(p_head.x, p_body.x) + r_body + 2.0)))
	var min_y := maxi(1, int(floorf(minf(p_head.y, p_body.y) - r_body - 2.0)))
	var max_y := mini(bh - 2, int(ceilf(maxf(p_head.y, p_body.y) + r_body + 2.0)))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var pt := Vector2(float(x), float(y))
			var proj := clampf((pt - p_head).dot(seg) / seg_len2, 0.0, 1.0)
			var closest := p_head + seg * proj
			var local_r := lerpf(r_head, r_body, proj)
			var d := pt.distance_to(closest)
			if d > local_r:
				continue
			# Smooth top-lit cylindrical pixel-art shading matching Head's exact 6-stop skin ramp!
			var shade := clampf(0.62 - (pt.y - closest.y) / maxf(1.0, local_r) * 0.44 - (pt.x - closest.x) / maxf(1.0, local_r) * 0.14, 0.08, 0.90)
			var col := _sample_stops_color(skin_stops, shade)
			if is_shiny:
				col = col.lerp(Color("#FFE872"), 0.24)
			col.a = 1.0
			var existing := out_img.get_pixel(x, y)
			if existing.a8 < 128:
				out_img.set_pixel(x, y, col)
			else:
				var ex_lum := existing.r * 0.299 + existing.g * 0.587 + existing.b * 0.114
				if ex_lum < 0.24 and d < local_r * 0.85:
					out_img.set_pixel(x, y, existing.lerp(col, 0.78))


static func _melt_head_body_seam(out_img: Image, head_layer: Image, head_meta: PackedByteArray, skin_stops: Array[Color], is_shiny: bool) -> void:
	## Composites `head_layer` cleanly onto `out_img` with:
	##   1) 100% interior dark-outline dissolution (strips cutout borders ONLY where Head overlaps Body,
	##      keeping eyes/snout (`head_meta == 2`) AND outer air silhouettes razor-sharp!)
	##   2) 5-pixel geodesic color & luminance diffusion radiating from the exact Head↔Body contact seam
	##      (preserving local scale/feather texture detail while eliminating EVERY hard color/neck line!)
	var bw := out_img.get_width()
	var bh := out_img.get_height()
	var n_px := bw * bh

	# Track original body occupancy & combined silhouette occupancy (for exterior-air detection)
	var body_occ := PackedByteArray()
	var head_occ := PackedByteArray()
	var comb_occ := PackedByteArray()
	body_occ.resize(n_px)
	head_occ.resize(n_px)
	comb_occ.resize(n_px)
	for y in range(bh):
		for x in range(bw):
			var idx := y * bw + x
			var b_on := out_img.get_pixel(x, y).a8 >= 128
			var h_on := head_layer.get_pixel(x, y).a8 >= 128
			body_occ[idx] = 1 if b_on else 0
			head_occ[idx] = 1 if h_on else 0
			comb_occ[idx] = 1 if (b_on or h_on) else 0

	# Mark exterior silhouette pixels (opaque pixels touching transparent air on combined creature)
	var is_ext := PackedByteArray()
	is_ext.resize(n_px)
	is_ext.fill(0)
	for y in range(bh):
		for x in range(bw):
			var idx := y * bw + x
			if comb_occ[idx] == 0:
				continue
			if x == 0 or x == bw - 1 or y == 0 or y == bh - 1 \
				or comb_occ[idx - 1] == 0 or comb_occ[idx + 1] == 0 \
				or comb_occ[idx - bw] == 0 or comb_occ[idx + bw] == 0:
				is_ext[idx] = 1

	# Pass A: Dissolve dark carved-edge / internal outline pixels on `out_img` right adjacent to `head_layer`
	var body_fix := out_img.duplicate() as Image
	for y in range(1, bh - 1):
		for x in range(1, bw - 1):
			var idx := y * bw + x
			if body_occ[idx] == 0 or is_ext[idx] == 1:
				continue
			# Check if within 3px of head_layer
			var near_h := false
			for oy in range(-3, 4):
				var ny := y + oy
				if ny < 0 or ny >= bh: continue
				for ox in range(-3, 4):
					var nx := x + ox
					if nx < 0 or nx >= bw: continue
					if head_occ[ny * bw + nx] == 1:
						near_h = true
						break
				if near_h:
					break
			if not near_h:
				continue
			var bp := out_img.get_pixel(x, y)
			var blum := bp.r * 0.299 + bp.g * 0.587 + bp.b * 0.114
			if blum < 0.24:
				var rs := 0.0
				var gs := 0.0
				var bs := 0.0
				var cnt := 0.0
				for oy in range(-2, 3):
					for ox in range(-2, 3):
						var nx := x + ox
						var ny := y + oy
						if nx < 0 or nx >= bw or ny < 0 or ny >= bh: continue
						var np := out_img.get_pixel(nx, ny)
						if np.a8 < 128: continue
						var nlum := np.r * 0.299 + np.g * 0.587 + np.b * 0.114
						if nlum >= 0.25:
							rs += np.r; gs += np.g; bs += np.b; cnt += 1.0
				if cnt > 0.0:
					body_fix.set_pixel(x, y, Color(rs / cnt, gs / cnt, bs / cnt, 1.0))
	out_img.copy_from(body_fix)

	# Pass B: Identify Head's interior cutout border (within 2px of head_occ==0, overlapping body_occ==1,
	# NOT exterior air, NOT face-protected) and stamp Head cleanly while dissolving dark border pixels!
	var seam_dist := PackedInt32Array()
	seam_dist.resize(n_px)
	seam_dist.fill(-1)
	var bfs_q: Array[Vector2i] = []

	for y in range(1, bh - 1):
		for x in range(1, bw - 1):
			var idx := y * bw + x
			if head_occ[idx] == 0:
				continue
			var hp := head_layer.get_pixel(x, y)
			var protected_face := (head_meta[idx] == 2)
			# Detect if this head pixel is within 2px of head_occ==0 AND has body_only pixels nearby (true contact seam!)
			var near_head_edge := false
			var touches_body_only := false
			for oy in range(-2, 3):
				var ny := y + oy
				if ny < 0 or ny >= bh: continue
				for ox in range(-2, 3):
					var nx := x + ox
					if nx < 0 or nx >= bw: continue
					var nidx := ny * bw + nx
					if head_occ[nidx] == 0:
						near_head_edge = true
						if body_occ[nidx] == 1:
							touches_body_only = true
			if touches_body_only and is_ext[idx] == 0 and not protected_face:
				# Check immediate 4-neighbor contact for geodesic seed dist = 0
				if (head_occ[idx - 1] == 0 and body_occ[idx - 1] == 1) \
					or (head_occ[idx + 1] == 0 and body_occ[idx + 1] == 1) \
					or (head_occ[idx - bw] == 0 and body_occ[idx - bw] == 1) \
					or (head_occ[idx + bw] == 0 and body_occ[idx + bw] == 1):
					seam_dist[idx] = 0
					bfs_q.append(Vector2i(x, y))

				var hp_lum := hp.r * 0.299 + hp.g * 0.587 + hp.b * 0.114
				# Measure brightest interior non-edge Head skin neighbor to detect colored dark outlines too!
				var max_nb_lum := hp_lum
				var ir := 0.0; var ig := 0.0; var ib := 0.0; var icnt := 0.0
				for oy in range(-2, 3):
					for ox in range(-2, 3):
						var nx := x + ox; var ny := y + oy
						if nx < 0 or nx >= bw or ny < 0 or ny >= bh: continue
						var nidx := ny * bw + nx
						if head_occ[nidx] == 1:
							var np := head_layer.get_pixel(nx, ny)
							var nlum := np.r * 0.299 + np.g * 0.587 + np.b * 0.114
							if nlum > max_nb_lum:
								max_nb_lum = nlum
							if nlum >= 0.26:
								ir += np.r; ig += np.g; ib += np.b; icnt += 1.0
				var is_internal_outline := near_head_edge and (hp_lum < 0.30 or (max_nb_lum - hp_lum) > 0.14)
				if is_internal_outline:
					var bp := out_img.get_pixel(x, y)
					var rep := bp
					if icnt > 0.0:
						var h_skin := Color(ir / icnt, ig / icnt, ib / icnt, 1.0)
						rep = h_skin.lerp(bp, 0.52) if bp.a8 >= 128 else h_skin
					elif bp.a8 < 128:
						rep = _sample_stops_color(skin_stops, 0.38)
					rep.a = 1.0
					out_img.set_pixel(x, y, rep)
					continue
			out_img.set_pixel(x, y, hp)

	# Also seed body_only pixels directly touching non-face head pixels at dist = 0
	for y in range(1, bh - 1):
		for x in range(1, bw - 1):
			var idx := y * bw + x
			if body_occ[idx] == 0 or head_occ[idx] == 1 or is_ext[idx] == 1:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nidx := (y + d.y) * bw + (x + d.x)
				if head_occ[nidx] == 1 and head_meta[nidx] != 2:
					if seam_dist[idx] < 0:
						seam_dist[idx] = 0
						bfs_q.append(Vector2i(x, y))
					break

	# Pass C: Multi-ring Geodesic BFS radiating 3px UP into lower neck & 5px DOWN into shoulders/chest!
	var qi := 0
	while qi < bfs_q.size():
		var p: Vector2i = bfs_q[qi]
		qi += 1
		var cur_d: int = seam_dist[p.y * bw + p.x]
		if cur_d >= 5:
			continue
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx < 1 or nx >= bw - 1 or ny < 1 or ny >= bh - 1:
				continue
			var nidx := ny * bw + nx
			if comb_occ[nidx] == 0 or is_ext[nidx] == 1 or seam_dist[nidx] >= 0:
				continue
			if head_meta[nidx] == 2:
				continue
			# Restrict upward bleed into Head to 2px so facial markings stay razor-crisp; allow 5px down into Body!
			if head_occ[nidx] == 1 and cur_d >= 2:
				continue
			seam_dist[nidx] = cur_d + 1
			bfs_q.append(Vector2i(nx, ny))

	# Pass D: Detail-preserving Geodesic Color & Shading Diffusion across the neck ribbon (2 light passes)
	# Smooths hue + base tone across Head↔Body while retaining 55% of local high-frequency scale/feather detail!
	for _iter in range(2):
		var prev := out_img.duplicate() as Image
		for p: Vector2i in bfs_q:
			var idx := p.y * bw + p.x
			var sd: int = seam_dist[idx]
			if sd < 0 or sd > 4 or is_ext[idx] == 1 or head_meta[idx] == 2:
				continue
			var cur := prev.get_pixel(p.x, p.y)
			var cur_lum := cur.r * 0.299 + cur.g * 0.587 + cur.b * 0.114
			var rs := 0.0; var gs := 0.0; var bs := 0.0; var ws := 0.0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var nx := p.x + ox; var ny := p.y + oy
					var nidx := ny * bw + nx
					if comb_occ[nidx] == 0 or is_ext[nidx] == 1:
						continue
					var np := prev.get_pixel(nx, ny)
					var nlum := np.r * 0.299 + np.g * 0.587 + np.b * 0.114
					# Ignore residual dark outline specks when averaging skin flow across seam
					if nlum < 0.18 and sd <= 1:
						continue
					var wt := 2.0 if (ox == 0 and oy == 0) else (1.3 if (ox == 0 or oy == 0) else 0.7)
					rs += np.r * wt; gs += np.g * wt; bs += np.b * wt; ws += wt
			if ws <= 0.001:
				continue
			var avg := Color(rs / ws, gs / ws, bs / ws, 1.0)
			var avg_lum := avg.r * 0.299 + avg.g * 0.587 + avg.b * 0.114
			# Keep 50% of local pixel micro-contrast so scale/feather texture never looks muddy or blurred!
			var detail_delta := clampf((cur_lum - avg_lum) * 0.50, -0.10, 0.10)
			var target := Color(
				clampf(avg.r + detail_delta, 0.0, 1.0),
				clampf(avg.g + detail_delta, 0.0, 1.0),
				clampf(avg.b + detail_delta, 0.0, 1.0),
				1.0
			)
			# Extra-strong smoothing directly on the 0..1 contact frontier, tapering cleanly to 0 at ring 4!
			var blend_weights: Array[float] = [0.78, 0.56, 0.36, 0.20, 0.10]
			var blend_w: float = blend_weights[sd]
			var blended := cur.lerp(target, blend_w)
			# If a dark seam crease still survived right on ring 0..1, lift it cleanly into avg!
			if sd <= 1 and cur_lum < 0.22 and avg_lum > 0.30:
				blended = avg
			blended.a = 1.0
			out_img.set_pixel(p.x, p.y, blended)
	if is_shiny:
		pass


static func _extract_palette_ramp_from_image(img: Image, fallback_ramp: Array) -> Array:
	## Samples the ACTUAL pixel-art color ramp directly from the Head sprite so the remapped
	## Body shares the Head's exact artist-painted shadow/mid/highlight/accent palette instead of
	## collapsing into flat generic elemental pink/brown!
	if img == null or img.is_empty():
		return fallback_ramp
	var w := img.get_width()
	var h := img.get_height()
	var samples: Array[Dictionary] = []
	var best_acc_col: Color = fallback_ramp[3] as Color
	var best_acc_score: float = -1.0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var px := img.get_pixel(x, y)
			if px.a8 < 180:
				continue
			var lum := px.r * 0.299 + px.g * 0.587 + px.b * 0.114
			if lum < 0.15 or lum > 0.97:
				continue
			var mx := maxf(px.r, maxf(px.g, px.b))
			var mn := minf(px.r, minf(px.g, px.b))
			var sat := (mx - mn) / maxf(0.001, mx)
			samples.append({ "lum": lum, "col": Color(px.r, px.g, px.b, 1.0), "sat": sat })
			var acc_score := sat * 1.4 + lum * 0.45
			if lum > 0.30 and lum < 0.92 and acc_score > best_acc_score:
				best_acc_score = acc_score
				best_acc_col = Color(px.r, px.g, px.b, 1.0)
	if samples.size() < 16:
		return fallback_ramp
	samples.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["lum"]) < float(b["lum"]))
	var n := samples.size()
	var c_deep: Color = (samples[clampi(int(float(n) * 0.12), 0, n - 1)]["col"] as Color).darkened(0.18)
	var c_mid: Color = samples[clampi(int(float(n) * 0.45), 0, n - 1)]["col"] as Color
	var c_hi: Color = samples[clampi(int(float(n) * 0.80), 0, n - 1)]["col"] as Color
	# Guarantee rich Gen-5 pixel-art tonal contrast WITHOUT washing chroma into milky white!
	# (Scale RGB proportionally rather than .lightened() which lerps toward desaturated white.)
	var d_lum := c_deep.r * 0.299 + c_deep.g * 0.587 + c_deep.b * 0.114
	var m_lum := c_mid.r * 0.299 + c_mid.g * 0.587 + c_mid.b * 0.114
	var h_lum := c_hi.r * 0.299 + c_hi.g * 0.587 + c_hi.b * 0.114
	if d_lum > 0.34:
		c_deep = c_deep.darkened(clampf((d_lum - 0.28) / maxf(0.1, d_lum), 0.24, 0.56))
		d_lum = c_deep.r * 0.299 + c_deep.g * 0.587 + c_deep.b * 0.114
	elif d_lum < 0.12 and d_lum > 0.01:
		var kd := minf(1.6, 0.14 / d_lum)
		c_deep = Color(minf(1.0, c_deep.r * kd), minf(1.0, c_deep.g * kd), minf(1.0, c_deep.b * kd), 1.0)
		d_lum = c_deep.r * 0.299 + c_deep.g * 0.587 + c_deep.b * 0.114
	if m_lum < 0.28 and m_lum > 0.02:
		var km := minf(1.55, 0.30 / m_lum)
		c_mid = Color(minf(1.0, c_mid.r * km), minf(1.0, c_mid.g * km), minf(1.0, c_mid.b * km), 1.0)
		m_lum = c_mid.r * 0.299 + c_mid.g * 0.587 + c_mid.b * 0.114
	if h_lum < 0.58 and h_lum > 0.04:
		var kh := minf(1.65, 0.62 / h_lum)
		c_hi = Color(minf(1.0, c_hi.r * kh), minf(1.0, c_hi.g * kh), minf(1.0, c_hi.b * kh), 1.0)
		h_lum = c_hi.r * 0.299 + c_hi.g * 0.587 + c_hi.b * 0.114
	if h_lum - d_lum < 0.34:
		c_deep = c_deep.darkened(0.26)
		c_hi = Color(minf(1.0, c_hi.r * 1.18), minf(1.0, c_hi.g * 1.18), minf(1.0, c_hi.b * 1.18), 1.0)
	return [c_deep, c_mid, c_hi, best_acc_col]


static func _analyze_body_luminance_and_hue(img: Image, bb: Rect2i) -> Dictionary:
	var min_lum := 1.0
	var max_lum := 0.0
	var hx_sum := 0.0
	var hy_sum := 0.0
	var h_cnt := 0
	var w := img.get_width()
	var h := img.get_height()
	for y in range(bb.position.y, mini(h, bb.end.y)):
		for x in range(bb.position.x, mini(w, bb.end.x)):
			var px := img.get_pixel(x, y)
			if px.a8 < 128:
				continue
			var lum := px.r * 0.299 + px.g * 0.587 + px.b * 0.114
			if lum >= 0.16:
				if lum < min_lum:
					min_lum = lum
				if lum > max_lum:
					max_lum = lum
				if px.s > 0.16:
					var ang := px.h * TAU
					hx_sum += cos(ang)
					hy_sum += sin(ang)
					h_cnt += 1
	if max_lum <= min_lum + 0.08:
		min_lum = 0.18
		max_lum = 0.88
	var dom_hue := 0.0
	if h_cnt > 8:
		dom_hue = fposmod(atan2(hy_sum, hx_sum) / TAU, 1.0)
	return { "min_lum": min_lum, "max_lum": max_lum, "dom_hue": dom_hue, "has_hue": h_cnt > 8 }


static func _remap_body_pixel_v2(px: Color, ramp: Array, body_stats: Dictionary, is_shiny: bool) -> Color:
	var lum := px.r * 0.299 + px.g * 0.587 + px.b * 0.114
	var c_deep: Color = ramp[0] as Color
	var c_mid: Color = ramp[1] as Color
	var c_hi: Color = ramp[2] as Color
	var c_acc: Color = ramp[3] as Color
	if is_shiny:
		c_mid = c_mid.lerp(Color("#FFD24C"), 0.26)
		c_hi = c_hi.lerp(Color("#FFF296"), 0.32)
		c_acc = Color("#FFE872")

	# Preserve crisp dark pixel-art outlines & deep anatomical shadow creases!
	if lum < 0.16:
		var ol_t := clampf(lum / 0.16, 0.0, 1.0)
		var c_ol := c_deep.darkened(0.62).lerp(c_deep.darkened(0.28), ol_t)
		return Color(c_ol.r, c_ol.g, c_ol.b, px.a)

	var min_l := float(body_stats.get("min_lum", 0.18))
	var max_l := float(body_stats.get("max_lum", 0.88))
	var t_lum := clampf((lum - min_l) / maxf(0.18, max_l - min_l), 0.0, 1.0)
	# Subtle 6-band pixel-art shading quantization keeps internal scales/muscles super crisp!
	var t_q := lerpf(t_lum, floorf(t_lum * 5.0 + 0.5) / 5.0, 0.35)

	# Only map genuine SECONDARY color zones (belly/spikes/gems/flames distinct from dominant body hue) onto Head accent!
	var is_secondary := false
	if bool(body_stats.get("has_hue", false)) and px.s > 0.26 and lum > 0.26:
		var dh := absf(px.h - float(body_stats.get("dom_hue", 0.0)))
		if dh > 0.5:
			dh = 1.0 - dh
		is_secondary = dh > 0.11

	var out_col: Color
	if is_secondary:
		var acc_dark := c_acc.darkened(0.42).lerp(c_deep, 0.35)
		var acc_hi := c_acc.lightened(0.24)
		out_col = acc_dark.lerp(c_acc, t_q * 1.4) if t_q < 0.65 else c_acc.lerp(acc_hi, (t_q - 0.65) / 0.35)
	else:
		if t_q < 0.48:
			out_col = c_deep.lerp(c_mid, t_q / 0.48)
		else:
			out_col = c_mid.lerp(c_hi, (t_q - 0.48) / 0.52)
	return Color(out_col.r, out_col.g, out_col.b, px.a)


static func _remap_body_pixel_to_ramp(px: Color, ramp: Array, is_shiny: bool) -> Color:
	return _remap_body_pixel_v2(px, ramp, { "min_lum": 0.18, "max_lum": 0.88, "dom_hue": 0.0, "has_hue": false }, is_shiny)


static func _cleanup_disconnected_body_shards(img: Image, keep_ratio: float = 0.22) -> void:
	## Runs 4-connected BFS over opaque pixels and removes any small detached horn tips,
	## snout fragments, or frill speckles left floating after carving out the old head!
	var w := img.get_width()
	var h := img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)
	var comps: Array[Array] = []
	var max_size := 0
	var queue: Array[Vector2i] = []
	for y in range(h):
		for x in range(w):
			var idx := y * w + x
			if visited[idx] != 0 or img.get_pixel(x, y).a8 < 128:
				continue
			var comp: Array[Vector2i] = []
			queue.clear()
			queue.append(Vector2i(x, y))
			visited[idx] = 1
			var qi := 0
			while qi < queue.size():
				var p: Vector2i = queue[qi]
				qi += 1
				comp.append(p)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = p.x + d.x
					var ny: int = p.y + d.y
					if nx < 0 or nx >= w or ny < 0 or ny >= h:
						continue
					var nidx := ny * w + nx
					if visited[nidx] != 0:
						continue
					if img.get_pixel(nx, ny).a8 >= 128:
						visited[nidx] = 1
						queue.append(Vector2i(nx, ny))
			if comp.size() > max_size:
				max_size = comp.size()
			comps.append(comp)
	var min_keep := maxi(28, int(float(max_size) * keep_ratio))
	for comp in comps:
		if comp.size() < min_keep:
			for p: Vector2i in comp:
				img.set_pixel(p.x, p.y, Color(0.0, 0.0, 0.0, 0.0))


static func _extract_clean_head_mask(head_img: Image, hr: Rect2i) -> Dictionary:
	## Extracts ONLY the primary connected head component inside `hr` (eliminating stray wing tips
	## or claws that poke into the corners of the crop rectangle) and returns tight bounds!
	var hw := maxi(1, hr.size.x)
	var hh := maxi(1, hr.size.y)
	var mask := PackedByteArray()
	mask.resize(hw * hh)
	mask.fill(0)
	var iw := head_img.get_width()
	var ih := head_img.get_height()
	var cx := hw / 2
	var cy := hh / 2
	var seed := Vector2i(-1, -1)
	var best_d2 := 999999
	for ly in range(hh):
		var sy := hr.position.y + ly
		if sy < 0 or sy >= ih:
			continue
		for lx in range(hw):
			var sx := hr.position.x + lx
			if sx < 0 or sx >= iw:
				continue
			if head_img.get_pixel(sx, sy).a8 >= 128:
				var d2 := (lx - cx) * (lx - cx) + (ly - cy) * (ly - cy)
				if d2 < best_d2:
					best_d2 = d2
					seed = Vector2i(lx, ly)
	if seed.x < 0:
		return { "mask": mask, "w": hw, "h": hh, "tight": Rect2i(0, 0, hw, hh), "count": 0 }
	var q: Array[Vector2i] = [seed]
	mask[seed.y * hw + seed.x] = 1
	var qi := 0
	var min_x := seed.x
	var max_x := seed.x
	var min_y := seed.y
	var max_y := seed.y
	while qi < q.size():
		var p: Vector2i = q[qi]
		qi += 1
		if p.x < min_x: min_x = p.x
		if p.x > max_x: max_x = p.x
		if p.y < min_y: min_y = p.y
		if p.y > max_y: max_y = p.y
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx < 0 or nx >= hw or ny < 0 or ny >= hh:
				continue
			var nidx: int = ny * hw + nx
			if mask[nidx] != 0:
				continue
			var sx: int = hr.position.x + nx
			var sy: int = hr.position.y + ny
			if sx < 0 or sx >= iw or sy < 0 or sy >= ih:
				continue
			if head_img.get_pixel(sx, sy).a8 >= 128:
				mask[nidx] = 1
				q.append(Vector2i(nx, ny))
	return {
		"mask": mask, "w": hw, "h": hh,
		"tight": Rect2i(min_x, min_y, maxi(1, max_x - min_x + 1), maxi(1, max_y - min_y + 1)),
		"count": q.size(),
	}


static func _find_body_neck_socket(img: Image, target_pt: Vector2i, search_r: int) -> Vector2i:
	## Locates the closest surviving opaque neck/shoulder cluster on the remapped body after
	## carving out the old head so the grafted head locks solidly onto the real torso (zero gap!).
	var w := img.get_width()
	var h := img.get_height()
	var best_pt := target_pt
	var best_d2 := 999999.0
	var sum_x := 0.0
	var sum_y := 0.0
	var w_sum := 0.0
	for y in range(maxi(0, target_pt.y - search_r), mini(h, target_pt.y + search_r + 1)):
		for x in range(maxi(0, target_pt.x - search_r), mini(w, target_pt.x + search_r + 1)):
			if img.get_pixel(x, y).a8 < 128:
				continue
			var dx := float(x - target_pt.x)
			var dy := float(y - target_pt.y)
			var d2 := dx * dx + dy * dy
			if d2 < best_d2:
				best_d2 = d2
				best_pt = Vector2i(x, y)
			if d2 <= float(search_r * search_r):
				var wt := 1.0 / (4.0 + d2)
				sum_x += float(x) * wt
				sum_y += float(y) * wt
				w_sum += wt
	if w_sum > 0.0001:
		return Vector2i(int(roundf(lerpf(float(best_pt.x), sum_x / w_sum, 0.55))), int(roundf(lerpf(float(best_pt.y), sum_y / w_sum, 0.55))))
	return best_pt


static func _paint_shaded_neck_bridge(img: Image, p_head: Vector2, p_body: Vector2, radius: float, ramp: Array, is_shiny: bool) -> void:
	## Sculpts an organic shaded neck/collar connector between the grafted head base and the
	## surviving torso shoulder so head and body mesh into ONE unified creature silhouette!
	var w := img.get_width()
	var h := img.get_height()
	var c_deep: Color = ramp[0] as Color
	var c_mid: Color = ramp[1] as Color
	var c_hi: Color = ramp[2] as Color
	if is_shiny:
		c_mid = c_mid.lerp(Color("#FFD24C"), 0.24)
		c_hi = c_hi.lerp(Color("#FFF296"), 0.30)
	var dist := p_head.distance_to(p_body)
	var steps := maxi(4, int(ceilf(dist * 1.5)))
	var min_x := maxi(1, int(floorf(minf(p_head.x, p_body.x) - radius - 2.0)))
	var max_x := mini(w - 2, int(ceilf(maxf(p_head.x, p_body.x) + radius + 2.0)))
	var min_y := maxi(1, int(floorf(minf(p_head.y, p_body.y) - radius - 2.0)))
	var max_y := mini(h - 2, int(ceilf(maxf(p_head.y, p_body.y) + radius + 2.0)))
	var seg := p_body - p_head
	var seg_len2 := maxf(0.001, seg.length_squared())
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var pt := Vector2(float(x), float(y))
			var proj := clampf((pt - p_head).dot(seg) / seg_len2, 0.0, 1.0)
			var closest := p_head + seg * proj
			# Slightly fuller collar where it meets the body shoulders (proj -> 1.0)
			var local_r := radius * lerpf(0.84, 1.14, proj)
			var d := pt.distance_to(closest)
			if d > local_r:
				continue
			# Don't overwrite bright interior pixels that already exist on the body; fill gaps & soften cut edges
			var existing := img.get_pixel(x, y)
			var shade_y := clampf(0.55 - (pt.y - closest.y) / maxf(1.0, local_r) * 0.52, 0.0, 1.0)
			var col := c_deep.lerp(c_mid, shade_y * 1.6) if shade_y < 0.62 else c_mid.lerp(c_hi, (shade_y - 0.62) / 0.38)
			col.a = 1.0
			if existing.a8 < 128:
				img.set_pixel(x, y, col)
			else:
				var ex_lum := existing.r * 0.299 + existing.g * 0.587 + existing.b * 0.114
				if ex_lum < 0.19 and d < local_r * 0.80:
					# Soften hard dark interior cut-line pixels right inside the neck bridge!
					img.set_pixel(x, y, existing.lerp(col, 0.68))


const WINGED_SPECIES_ZONES: Dictionary = {
	## Winged creatures whose actual pixel-art dorsal wings graft behind wingless bodies!
	"sylphbreon":  { "left": Rect2i(8, 12, 26, 40),  "right": Rect2i(46, 10, 42, 42) },
	"aerobreon":   { "left": Rect2i(8, 16, 26, 36),  "right": Rect2i(48, 16, 42, 38) },
	"dracobreon":  { "left": Rect2i(8, 10, 26, 34),  "right": Rect2i(46, 10, 44, 38) },
	"chitinbreon": { "left": Rect2i(42, 14, 34, 30), "right": Rect2i(46, 20, 38, 30) },
	"charizard":   { "left": Rect2i(6, 10, 30, 38),  "right": Rect2i(50, 10, 40, 40) },
	"aerodactyl":  { "left": Rect2i(6, 10, 32, 38),  "right": Rect2i(50, 10, 42, 40) },
	"dragonite":   { "left": Rect2i(48, 14, 36, 34), "right": Rect2i(52, 16, 36, 36) },
	"salamence":   { "left": Rect2i(10, 12, 30, 34), "right": Rect2i(48, 12, 42, 36) },
	"flygon":      { "left": Rect2i(44, 14, 40, 34), "right": Rect2i(48, 18, 40, 36) },
	"lugia":       { "left": Rect2i(6, 10, 32, 40),  "right": Rect2i(50, 10, 42, 40) },
	"ho_oh":       { "left": Rect2i(6, 10, 32, 42),  "right": Rect2i(50, 10, 42, 42) },
	"moltres":     { "left": Rect2i(6, 10, 32, 40),  "right": Rect2i(50, 10, 42, 40) },
	"articuno":    { "left": Rect2i(6, 10, 32, 40),  "right": Rect2i(50, 10, 42, 40) },
	"zapdos":      { "left": Rect2i(6, 10, 32, 40),  "right": Rect2i(50, 10, 42, 40) },
	"reshiram":    { "left": Rect2i(6, 10, 32, 42),  "right": Rect2i(50, 10, 42, 42) },
	"zekrom":      { "left": Rect2i(6, 10, 32, 42),  "right": Rect2i(50, 10, 42, 42) },
	"yveltal":     { "left": Rect2i(6, 10, 32, 42),  "right": Rect2i(50, 10, 42, 42) },
	"giratina":    { "left": Rect2i(6, 10, 32, 42),  "right": Rect2i(50, 10, 42, 42) },
	"volcarona":   { "left": Rect2i(6, 12, 34, 42),  "right": Rect2i(50, 12, 40, 42) },
	"roaring_moon":{ "left": Rect2i(6, 10, 34, 42),  "right": Rect2i(50, 10, 42, 42) },
}

const TAIL_ORNAMENT_SPECIES: Array[String] = [
	"pyrobreon", "lithobreon", "sylphbreon", "maribreon", "venobreon",
	"voltabreon", "florabreon", "cryobreon", "spectbreon", "dracobreon",
	"umbrabreon", "ferrobreon", "charmander", "charizard", "pikachu", "raichu",
]


static func _extract_largest_rect_component(src_img: Image, rect: Rect2i) -> Dictionary:
	## Extracts ONLY the largest 4-connected opaque component inside `rect` (zero stray torso/claw pixels!).
	var rw := maxi(1, rect.size.x)
	var rh := maxi(1, rect.size.y)
	var mask := PackedByteArray()
	mask.resize(rw * rh)
	mask.fill(0)
	var visited := PackedByteArray()
	visited.resize(rw * rh)
	visited.fill(0)
	var iw := src_img.get_width()
	var ih := src_img.get_height()
	var best_comp: Array[Vector2i] = []
	var q: Array[Vector2i] = []
	for ly in range(rh):
		var sy := rect.position.y + ly
		if sy < 0 or sy >= ih:
			continue
		for lx in range(rw):
			var idx := ly * rw + lx
			if visited[idx] != 0:
				continue
			var sx := rect.position.x + lx
			if sx < 0 or sx >= iw:
				continue
			if src_img.get_pixel(sx, sy).a8 < 128:
				continue
			var comp: Array[Vector2i] = []
			q.clear()
			q.append(Vector2i(lx, ly))
			visited[idx] = 1
			var qi := 0
			while qi < q.size():
				var p: Vector2i = q[qi]
				qi += 1
				comp.append(p)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = p.x + d.x
					var ny: int = p.y + d.y
					if nx < 0 or nx >= rw or ny < 0 or ny >= rh:
						continue
					var nidx: int = ny * rw + nx
					if visited[nidx] != 0:
						continue
					var nsx: int = rect.position.x + nx
					var nsy: int = rect.position.y + ny
					if nsx < 0 or nsx >= iw or nsy < 0 or nsy >= ih:
						continue
					if src_img.get_pixel(nsx, nsy).a8 >= 128:
						visited[nidx] = 1
						q.append(Vector2i(nx, ny))
			if comp.size() > best_comp.size():
				best_comp = comp
	if best_comp.is_empty():
		return { "mask": mask, "w": rw, "h": rh, "tight": Rect2i(0, 0, rw, rh), "count": 0 }
	var min_x := rw
	var max_x := 0
	var min_y := rh
	var max_y := 0
	for p: Vector2i in best_comp:
		mask[p.y * rw + p.x] = 1
		if p.x < min_x: min_x = p.x
		if p.x > max_x: max_x = p.x
		if p.y < min_y: min_y = p.y
		if p.y > max_y: max_y = p.y
	return {
		"mask": mask, "w": rw, "h": rh,
		"tight": Rect2i(min_x, min_y, maxi(1, max_x - min_x + 1), maxi(1, max_y - min_y + 1)),
		"count": best_comp.size(),
	}


static func _graft_head_wings_behind_body(out_img: Image, head_img: Image, h_id: String, b_id: String, b_bb: Rect2i, is_shiny: bool, use_ref_theme: bool, hybrid_ramp: Array) -> void:
	## When fusing a WINGED Head species onto a WINGLESS Body species, scan Body's REAL dorsal
	## back-shoulder contour and mount BOTH a clean connected main rear wing + subtle far-side
	## companion wing behind the shoulders, palette-harmonized into the fused hybrid ramp!
	if head_img == null or WINGED_SPECIES_ZONES.has(b_id) or not WINGED_SPECIES_ZONES.has(h_id):
		return
	var wspec: Dictionary = WINGED_SPECIES_ZONES[h_id] as Dictionary
	var bw := out_img.get_width()
	var bh := out_img.get_height()
	var hw := head_img.get_width()
	var hh := head_img.get_height()

	# Scan actual dorsal upper-back contour on Body so wings root directly into real shoulder spine!
	var scan_x := clampi(b_bb.position.x + int(float(b_bb.size.x) * 0.54), 1, bw - 2)
	var spine_y := b_bb.position.y + int(float(b_bb.size.y) * 0.34)
	for y in range(b_bb.position.y, mini(bh - 1, b_bb.position.y + int(float(b_bb.size.y) * 0.65))):
		if out_img.get_pixel(scan_x, y).a8 >= 128:
			spine_y = y + 3
			break

	var r_rect: Rect2i = wspec.get("right", Rect2i(48, 12, 40, 38)) as Rect2i
	var r_comp := _extract_largest_rect_component(head_img, r_rect)
	if int(r_comp["count"]) < 45:
		return
	var r_mask: PackedByteArray = r_comp["mask"] as PackedByteArray
	var r_mw: int = int(r_comp["w"])
	var r_tight: Rect2i = r_comp["tight"] as Rect2i

	# 1) Main dorsal wing rooted snugly behind upper back/shoulder
	var w_scale := clampf(float(b_bb.size.y) / 68.0, 0.72, 0.94)
	var dw := maxi(10, int(roundf(float(r_tight.size.x) * w_scale)))
	var dh := maxi(10, int(roundf(float(r_tight.size.y) * w_scale)))
	var dst_x0 := clampi(scan_x - int(float(dw) * 0.24), 1, maxi(1, bw - dw - 1))
	var dst_y0 := clampi(spine_y - int(float(dh) * 0.72), 1, maxi(1, bh - dh - 1))
	for dy_i in range(dh):
		var ty := dst_y0 + dy_i
		if ty < 1 or ty >= bh - 1:
			continue
		var ly := clampi(r_tight.position.y + int(floorf(float(dy_i) / w_scale)), 0, r_rect.size.y - 1)
		var sy := clampi(r_rect.position.y + ly, 0, hh - 1)
		for dx_i in range(dw):
			var tx := dst_x0 + dx_i
			if tx < 1 or tx >= bw - 1 or out_img.get_pixel(tx, ty).a8 >= 128:
				continue
			var lx := clampi(r_tight.position.x + int(floorf(float(dx_i) / w_scale)), 0, r_mw - 1)
			if r_mask[ly * r_mw + lx] == 0:
				continue
			var sx := clampi(r_rect.position.x + lx, 0, hw - 1)
			var wp := head_img.get_pixel(sx, sy)
			if wp.a8 < 128:
				continue
			if use_ref_theme:
				wp = _remap_body_pixel_to_ramp(wp, hybrid_ramp, is_shiny)
			else:
				var w_remapped := _remap_body_pixel_to_ramp(wp, hybrid_ramp, is_shiny)
				wp = wp.lerp(w_remapped, 0.26)
				wp.a = 1.0
				if is_shiny:
					wp = wp.lerp(Color("#FFE872"), 0.20)
					wp.a = 1.0
			out_img.set_pixel(tx, ty, wp)

	# 2) Subtle far-side companion wing peeking upward-left behind upper neck/shoulder for true 3/4 symmetry!
	var l_rect: Rect2i = wspec.get("left", Rect2i(8, 12, 26, 36)) as Rect2i
	var l_comp := _extract_largest_rect_component(head_img, l_rect)
	if int(l_comp["count"]) >= 36:
		var l_mask: PackedByteArray = l_comp["mask"] as PackedByteArray
		var l_mw: int = int(l_comp["w"])
		var l_tight: Rect2i = l_comp["tight"] as Rect2i
		var lw_scale := w_scale * 0.78
		var ldw := maxi(8, int(roundf(float(l_tight.size.x) * lw_scale)))
		var ldh := maxi(8, int(roundf(float(l_tight.size.y) * lw_scale)))
		var l_x0 := clampi(scan_x - int(float(ldw) * 0.92), 1, maxi(1, bw - ldw - 1))
		var l_y0 := clampi(spine_y - int(float(ldh) * 0.86), 1, maxi(1, bh - ldh - 1))
		for dy_i in range(ldh):
			var ty := l_y0 + dy_i
			if ty < 1 or ty >= bh - 1:
				continue
			var ly := clampi(l_tight.position.y + int(floorf(float(dy_i) / lw_scale)), 0, l_rect.size.y - 1)
			var sy := clampi(l_rect.position.y + ly, 0, hh - 1)
			for dx_i in range(ldw):
				var tx := l_x0 + dx_i
				if tx < 1 or tx >= bw - 1 or out_img.get_pixel(tx, ty).a8 >= 128:
					continue
				var lx := clampi(l_tight.position.x + int(floorf(float(dx_i) / lw_scale)), 0, l_mw - 1)
				if l_mask[ly * l_mw + lx] == 0:
					continue
				var sx := clampi(l_rect.position.x + lx, 0, hw - 1)
				var wp := head_img.get_pixel(sx, sy)
				if wp.a8 < 128:
					continue
				if use_ref_theme:
					wp = _remap_body_pixel_to_ramp(wp, hybrid_ramp, is_shiny).darkened(0.14)
				else:
					var w_remapped := _remap_body_pixel_to_ramp(wp, hybrid_ramp, is_shiny)
					wp = wp.lerp(w_remapped, 0.30).darkened(0.14)
				wp.a = 1.0
				out_img.set_pixel(tx, ty, wp)


static func _graft_head_tail_ornament(out_img: Image, head_img: Image, h_id: String, b_bb: Rect2i, is_shiny: bool, use_ref_theme: bool, hybrid_ramp: Array) -> void:
	## Grafts ONLY clean connected lower-right tail tips (flame tip, rock club, aquatic fluke)
	## directly onto Body's real tail tip — NEVER grabs upper-right wing scraps!
	if head_img == null or not TAIL_ORNAMENT_SPECIES.has(h_id) or WINGED_SPECIES_ZONES.has(h_id):
		return
	var bw := out_img.get_width()
	var bh := out_img.get_height()
	var hw := head_img.get_width()
	var hh := head_img.get_height()
	# Find rightmost opaque pixel on body's lower-rear tail region
	var tail_x := -1
	var tail_y := b_bb.position.y + b_bb.size.y / 2
	var b_mid_y := b_bb.position.y + int(float(b_bb.size.y) * 0.25)
	for x in range(mini(bw - 1, b_bb.end.x), maxi(0, b_bb.position.x + int(float(b_bb.size.x) * 0.62)), -1):
		for y in range(b_mid_y, mini(bh, b_bb.end.y)):
			if out_img.get_pixel(x, y).a8 >= 128:
				tail_x = x
				tail_y = y
				break
		if tail_x >= 0:
			break
	if tail_x < 0:
		return
	# Extract ONLY the clean connected component in the LOWER-RIGHT quadrant of head_img!
	var h_bb := _compute_opaque_bounds(head_img)
	var tr_w := mini(20, maxi(10, h_bb.size.x / 3))
	var tr_x := maxi(0, h_bb.end.x - tr_w)
	var lower_y0 := h_bb.position.y + int(float(h_bb.size.y) * 0.36)
	var tr_h := mini(24, maxi(10, h_bb.end.y - lower_y0))
	var tail_rect := Rect2i(tr_x, clampi(lower_y0, 0, maxi(0, hh - tr_h)), tr_w, tr_h)
	var t_comp := _extract_largest_rect_component(head_img, tail_rect)
	var t_cnt: int = int(t_comp["count"])
	if t_cnt < 24 or t_cnt > 220:
		return
	var t_mask: PackedByteArray = t_comp["mask"] as PackedByteArray
	var t_mw: int = int(t_comp["w"])
	var t_tight: Rect2i = t_comp["tight"] as Rect2i
	if t_tight.size.y > 22 or t_tight.size.x > 18:
		return
	var dst_x0 := clampi(tail_x - 6, 1, maxi(1, bw - t_tight.size.x - 1))
	var dst_y0 := clampi(tail_y - t_tight.size.y / 2, 1, maxi(1, bh - t_tight.size.y - 1))
	for dy_i in range(t_tight.size.y):
		var ty := dst_y0 + dy_i
		if ty < 1 or ty >= bh - 1:
			continue
		var ly := t_tight.position.y + dy_i
		var sy := clampi(tail_rect.position.y + ly, 0, hh - 1)
		for dx_i in range(t_tight.size.x):
			var tx := dst_x0 + dx_i
			if tx < 1 or tx >= bw - 1:
				continue
			if dx_i < 4 and out_img.get_pixel(tx, ty).a8 >= 128:
				continue
			var lx := t_tight.position.x + dx_i
			if t_mask[ly * t_mw + lx] == 0:
				continue
			var tp := head_img.get_pixel(clampi(tail_rect.position.x + lx, 0, hw - 1), sy)
			if tp.a8 < 128:
				continue
			if use_ref_theme:
				tp = _remap_body_pixel_to_ramp(tp, hybrid_ramp, is_shiny)
			else:
				var tr_col := _remap_body_pixel_to_ramp(tp, hybrid_ramp, is_shiny)
				tp = tp.lerp(tr_col, 0.28)
				tp.a = 1.0
				if is_shiny:
					tp = tp.lerp(Color("#FFE872"), 0.20)
					tp.a = 1.0
			out_img.set_pixel(tx, ty, tp)


static func _paint_hybrid_dorsal_traits(out_img: Image, h_id: String, b_id: String, b_bb: Rect2i, head_ramp: Array, body_ramp: Array) -> void:
	## Adds subtle pixel-art chest Braille runes ONLY when a Regi Head fuses onto a NON-Regi Body
	## (never double-stamps a tiny second Braille face onto another Regi monolith's stomach!).
	var bw := out_img.get_width()
	var bh := out_img.get_height()
	var acc: Color = (head_ramp[3] as Color).lerp(body_ramp[3] as Color, 0.22)
	acc.a = 1.0
	if h_id.begins_with("regi") and not b_id.begins_with("regi"):
		var cx := b_bb.position.x + int(float(b_bb.size.x) * 0.44)
		var cy := b_bb.position.y + int(float(b_bb.size.y) * 0.56)
		for dot_off: Vector2i in [Vector2i(-3, -2), Vector2i(0, -2), Vector2i(3, -2), Vector2i(-2, 1), Vector2i(2, 1), Vector2i(0, 3)]:
			var px := clampi(cx + dot_off.x, 1, bw - 2)
			var py := clampi(cy + dot_off.y, 1, bh - 2)
			if out_img.get_pixel(px, py).a8 >= 128:
				out_img.set_pixel(px, py, acc)
				if out_img.get_pixel(px, py - 1).a8 >= 128:
					out_img.set_pixel(px, py - 1, (head_ramp[0] as Color).darkened(0.55))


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
	if not body_tex and is_jurassic_pair(h_id,b_id):
		# Render both styles on the available donor if a partner pack is missing.
		body_tex = _resolve_base_texture(h_id)
	if body_tex and norm_var == VARIANT_REFERENCE:
		var identity := h_id + "." + b_id
		var myth := MythArt.theme(h_id, identity)
		var palette: Array = _resolve_species_color_ramp(h_id)
		var accent: Color = palette[3] if is_shiny else palette[2]
		return MythArt.draw(body_tex, identity, myth, [palette[1], palette[2], accent]) as ImageTexture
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

	var head_img: Image = null
	if head_tex != null:
		var head_src := head_tex.get_image()
		if head_src != null and not head_src.is_empty():
			head_img = head_src.duplicate() as Image
			if head_img.is_compressed():
				head_img.decompress()
			if head_img.get_format() != Image.FORMAT_RGBA8:
				head_img.convert(Image.FORMAT_RGBA8)

	var bw := body_img.get_width()
	var bh := body_img.get_height()
	var fallback_ramp: Array = _resolve_species_color_ramp(h_id)
	var body_fallback_ramp: Array = _resolve_species_color_ramp(b_id)
	var body_ramp: Array = _extract_palette_ramp_from_image(body_img, body_fallback_ramp)
	var use_ref_theme: bool = (norm_var == VARIANT_REFERENCE)
	var head_ramp: Array = fallback_ramp
	if use_ref_theme:
		var t_info := get_reference_theme_info(h_id, b_id)
		var raw_r: Array = t_info.get("ramp", []) as Array
		if raw_r.size() == 4:
			head_ramp = [Color(str(raw_r[0])), Color(str(raw_r[1])), Color(str(raw_r[2])), Color(str(raw_r[3]))]
	elif head_img != null and not SPECIES_PALETTE_RAMPS.has(h_id):
		head_ramp = _extract_palette_ramp_from_image(head_img, fallback_ramp)

	# Sample Head's full painted 6-stop 12-bin hue-clustered skin palette + vibrant elemental accent
	# so Body transforms cleanly into a cohesive, 100% INTACT Dual-Elemental Resonance Form
	# (ZERO cut-and-paste head swapping, ZERO broken neck seams, ZERO decapitation!).
	var full_head_rect := Rect2i(0, 0, head_img.get_width(), head_img.get_height()) if head_img != null else Rect2i(0, 0, 1, 1)
	var full_head_mask := PackedByteArray()
	if head_img != null:
		full_head_mask.resize(full_head_rect.size.x * full_head_rect.size.y)
		full_head_mask.fill(1)

	var skin_stops: Array[Color] = []
	var head_acc_col: Color = head_ramp[3] as Color
	if use_ref_theme or head_img == null or h_id == b_id:
		var r0: Color = head_ramp[0] as Color
		var r1: Color = head_ramp[1] as Color
		var r2: Color = head_ramp[2] as Color
		skin_stops = [r0, r0.lerp(r1, 0.50), r1, r1.lerp(r2, 0.48), r2, r2.lerp(Color(1.0, 1.0, 1.0, 1.0), 0.22)]
	else:
		var pal := _extract_head_quantile_palette(head_img, full_head_rect, full_head_mask, full_head_rect.size.x, head_ramp)
		skin_stops = pal["stops"] as Array[Color]
		head_acc_col = pal["accent"] as Color

	# 1. Empirical CDF Quantile Dual-Elemental Resonance Transfer onto 100% INTACT Body silhouette!
	# Keeps 100% of Body's original hand-drawn pixel-art anatomy, eyes, teeth, jaw, wings, and outlines unbroken!
	var out_img := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	out_img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var b_bb := _compute_opaque_bounds(body_img)
	var body_cdf_stats := _build_body_cdf_and_hue(body_img, b_bb)
	for y in range(b_bb.position.y, mini(bh, b_bb.end.y)):
		for x in range(b_bb.position.x, mini(bw, b_bb.end.x)):
			var px := body_img.get_pixel(x, y)
			if px.a8 < 128:
				continue
			out_img.set_pixel(x, y, _remap_body_pixel_v4(px, skin_stops, head_acc_col, body_cdf_stats, is_shiny))

	if use_ref_theme or FossilArt.supports(h_id, b_id):
		out_img = FossilArt.render(out_img, b_bb, h_id, b_id, use_ref_theme, skin_stops, head_acc_col)
		bw = out_img.get_width()
		bh = out_img.get_height()

	# 2. Crisp 1px dark-ink outer silhouette outline pass ONLY on exterior transparent boundary
	var c_outline: Color = skin_stops[0].darkened(0.72)
	var ol_v := maxf(c_outline.r, maxf(c_outline.g, c_outline.b))
	if ol_v > 0.15:
		var k_ol := 0.15 / ol_v
		c_outline = Color(c_outline.r * k_ol, c_outline.g * k_ol, c_outline.b * k_ol, 1.0)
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
	MythArt._cache.clear()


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


static var _egg_tex_cache: Dictionary = {}
static var _full_body_icon_cache: Dictionary = {} # key -> normalized square full-body Texture2D
static var _full_body_icon_order: Array[String] = []
const MAX_FULL_BODY_ICON_CACHE: int = 512


static func normalize_full_body_icon_texture(src_tex: Texture2D, margin_ratio: float = 0.08) -> Texture2D:
	## Re-frames ANY creature texture onto a centered square RGBA8 canvas sized tightly around its
	## full opaque bounding box (`get_used_rect()`) with uniform breathing margin (~8% each side).
	## Preserves native pixel-art sharpness (zero resampling/cropping!) while giving every base
	## species, Mesozoic native, fusion, triple, and Fossil Egg the exact same visual scale in
	## Party, Save Slot, AmberBox, and Bag icon strips!
	if src_tex == null:
		return null
	var ckey := "%s|%d|%.2f" % [src_tex.resource_path, src_tex.get_instance_id(), margin_ratio]
	if _full_body_icon_cache.has(ckey):
		return _full_body_icon_cache[ckey] as Texture2D

	var img: Image = src_tex.get_image()
	if img == null or img.is_empty():
		return src_tex
	if img.is_compressed():
		img = img.duplicate() as Image
		img.decompress()
	var used: Rect2i = img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return src_tex

	var max_dim: int = maxi(used.size.x, used.size.y)
	var pad: int = maxi(2, int(round(float(max_dim) * clampf(margin_ratio, 0.0, 0.25))))
	var side: int = max_dim + pad * 2
	var dst_x: int = int(floor(float(side - used.size.x) * 0.5))
	var dst_y: int = int(floor(float(side - used.size.y) * 0.5))

	var out_tex: Texture2D = src_tex
	if not (img.get_width() == side and img.get_height() == side and used.position.x == dst_x and used.position.y == dst_y):
		var rgba_src: Image = img
		if rgba_src.get_format() != Image.FORMAT_RGBA8:
			rgba_src = img.duplicate() as Image
			rgba_src.convert(Image.FORMAT_RGBA8)
		var out_img := Image.create(side, side, false, Image.FORMAT_RGBA8)
		out_img.fill(Color(0.0, 0.0, 0.0, 0.0))
		out_img.blit_rect(rgba_src, used, Vector2i(dst_x, dst_y))
		out_tex = ImageTexture.create_from_image(out_img)

	_full_body_icon_cache[ckey] = out_tex
	_full_body_icon_order.append(ckey)
	while _full_body_icon_order.size() > MAX_FULL_BODY_ICON_CACHE:
		var oldest_k: String = _full_body_icon_order.pop_front()
		_full_body_icon_cache.erase(oldest_k)
	return out_tex


static func get_fossil_egg_texture(accent_hex: String = "ffb020") -> Texture2D:
	var key := accent_hex.strip_edges().trim_prefix("#").to_lower()
	if not Color.html_is_valid(key):
		key = "ffb020"
	if _egg_tex_cache.has(key):
		return _egg_tex_cache[key] as Texture2D

	var accent: Color = Color.html(key)
	var accent_hi: Color = accent.lightened(0.42)
	var accent_lo: Color = accent.darkened(0.32)
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# Crisp 24x24 pixel-art Amber Fossil Egg:
	#   . = transparent, S = ground shadow, O = obsidian outline,
	#   h = specular highlight, l = warm cream shell, m = mid bone, d = deep shade,
	#   A = amber crystal spot, H = amber glint, D = dark amber vein
	var rows: Array[String] = [
		"........................",
		"........................",
		".........OOOOOO.........",
		"........OllllmmO........",
		".......OlhhllllmO.......",
		"......OlhllAAllmO.......",
		"......OllhAHAllmO.......",
		".....OllllADAllmmO......",
		".....OllllllmmmmmdO.....",
		"....OllAAllllllmmmdO....",
		"....OlAHAllllAAmmmdO....",
		"....OllDAlllAHAmmdO.....",
		"....OlllllllADAmmdO.....",
		"....OlllmmllllmmmdO.....",
		"....OllmmAAmmmmmmddO....",
		".....OmmAHAmmdmmmddO....",
		".....OmmADAmddmmddO.....",
		"......OmmmddddmddO......",
		".......OmmddddddO.......",
		"........OOddddOO........",
		".......SSOOOOOOSS.......",
		"......SSSSSSSSSSSS......",
		"........................",
		"........................",
	]
	var col_outline := Color("#16131C")
	var col_hi := Color("#FFF9E8")
	var col_light := Color("#EDE0C4")
	var col_mid := Color("#CEB995")
	var col_dark := Color("#9A815E")
	var col_shadow := Color(0.05, 0.04, 0.08, 0.50)

	for y in range(mini(24, rows.size())):
		var row_s: String = rows[y]
		for x in range(mini(24, row_s.length())):
			var ch: String = row_s.substr(x, 1)
			match ch:
				"O": img.set_pixel(x, y, col_outline)
				"h": img.set_pixel(x, y, col_hi)
				"l": img.set_pixel(x, y, col_light)
				"m": img.set_pixel(x, y, col_mid)
				"d": img.set_pixel(x, y, col_dark)
				"A": img.set_pixel(x, y, accent)
				"H": img.set_pixel(x, y, accent_hi)
				"D": img.set_pixel(x, y, accent_lo)
				"S": img.set_pixel(x, y, col_shadow)

	var tex := ImageTexture.create_from_image(img)
	_egg_tex_cache[key] = tex
	return tex


static func _apply_fossil_egg_visual(target_node: CanvasItem, mon: Dictionary) -> Dictionary:
	var accent_hex := str(mon.get("egg_accent_hex", "ffb020")).strip_edges()
	var egg_tex := get_fossil_egg_texture(accent_hex)
	target_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	target_node.material = null
	target_node.modulate = Color.WHITE
	if target_node is TextureRect:
		(target_node as TextureRect).texture = egg_tex
	elif target_node is Sprite2D:
		(target_node as Sprite2D).texture = egg_tex
	return {
		"texture": egg_tex,
		"material": null,
		"is_custom_sprite": true,
		"is_icon": true,
		"is_egg": true,
		"source_path": "procedural_fossil_egg",
	}


static func apply_creature_icon(target_node: CanvasItem, mon: Dictionary) -> Dictionary:
	## Applies a crisp, UNCROPPED, uniformly-framed full-body TEXTURE_FILTER_NEAREST icon
	## for all ported Infinite Fusion Base, 2-Way Fusion, Triple Fusion, Mesozoic native,
	## Legendary/Deoxys alternate forme, and Fossil Egg entries (with Shiny support)!
	if target_node == null:
		return {}
	target_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if bool(mon.get("is_egg", false)):
		return _apply_fossil_egg_visual(target_node, mon)
	if not resolve_effective_sprite_key(mon).is_empty():
		return _apply_normalized_fallback_icon(target_node, mon)
	var is_single := (not bool(mon.get("is_fused", false))) and (not bool(mon.get("is_triple_fused", false)))
	var base_sp := str(mon.get("species_id", "")).strip_edges().to_lower()
	var eff_vis_id := LegendaryFormManager.resolve_effective_visual_species_id(mon) if is_single else base_sp
	# Active Legendary / Deoxys alternate formes (e.g. kyurem_white, necrozma_dusk_mane, deoxys_attack)
	# MUST NEVER silently fall back to their base species icon when absent from SpriteRegistry!
	if is_single and not eff_vis_id.is_empty() and eff_vis_id != base_sp and not SpriteRegistry.has_manifest_entry(eff_vis_id):
		return _apply_normalized_fallback_icon(target_node, mon)
	var sr_key := eff_vis_id if (is_single and not eff_vis_id.is_empty() and SpriteRegistry.has_manifest_entry(eff_vis_id)) else SpriteRegistry.resolve_creature_key(mon)
	if not sr_key.is_empty() and SpriteRegistry.has_manifest_entry(sr_key):
		var sr_alt := SpriteRegistry.get_creature_alt_index(mon)
		# Use the crisp full-body battle sprite (never cropped upper-body *_icon.png mugshots!)
		# and frame its tight opaque silhouette uniformly so every species matches in scale!
		var ic_tex := SpriteRegistry.get_battle_sprite(sr_key, sr_alt, false)
		if ic_tex == null:
			ic_tex = SpriteRegistry.get_menu_icon(sr_key, sr_alt)
		if ic_tex != null:
			var is_sh := bool(mon.get("is_shiny", mon.get("shiny", false)))
			var sp_hint := eff_vis_id if (is_single and not eff_vis_id.is_empty()) else str(mon.get("species_id", sr_key)).strip_edges().to_lower()
			var used_ded_shiny := false
			if is_sh and is_single:
				var ded_sh := ShinyVisuals.load_dedicated_shiny_texture(sp_hint)
				if ded_sh != null:
					ic_tex = ded_sh
					used_ded_shiny = true
			ic_tex = normalize_full_body_icon_texture(ic_tex)
			if target_node is TextureRect:
				(target_node as TextureRect).texture = ic_tex
			elif target_node is Sprite2D:
				(target_node as Sprite2D).texture = ic_tex
			if used_ded_shiny:
				target_node.material = null
				target_node.modulate = Color.WHITE
			else:
				var shiny_lookup_key := sp_hint if (is_single and not sp_hint.is_empty()) else sr_key
				SpriteRegistry.apply_shiny_presentation(target_node, shiny_lookup_key, is_sh, sr_alt)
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
		var full_p := str(if_entry.get("sprite_path", "")).strip_edges()
		var icon_p := full_p if (not full_p.is_empty() and (ResourceLoader.exists(full_p) or FileAccess.file_exists(full_p))) else str(if_entry.get("icon_path", "")).strip_edges()
		if not icon_p.is_empty() and (ResourceLoader.exists(icon_p) or FileAccess.file_exists(icon_p)):
			var ic_tex: Texture2D = ResourceLoader.load(icon_p) as Texture2D if ResourceLoader.exists(icon_p) else PortedDexLoader.get_texture_cached(icon_p)
			if ic_tex != null:
				ic_tex = normalize_full_body_icon_texture(ic_tex)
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
	return _apply_normalized_fallback_icon(target_node, mon)


static func _apply_normalized_fallback_icon(target_node: CanvasItem, mon: Dictionary) -> Dictionary:
	var vis: Dictionary = apply_creature_visual(target_node, mon)
	var raw_tex: Texture2D = null
	if target_node is TextureRect:
		raw_tex = (target_node as TextureRect).texture
	elif target_node is Sprite2D:
		raw_tex = (target_node as Sprite2D).texture
	elif vis.get("texture") is Texture2D:
		raw_tex = vis["texture"] as Texture2D
	if raw_tex != null:
		var norm_tex: Texture2D = normalize_full_body_icon_texture(raw_tex)
		if norm_tex != null:
			if target_node is TextureRect:
				(target_node as TextureRect).texture = norm_tex
			elif target_node is Sprite2D:
				(target_node as Sprite2D).texture = norm_tex
			vis["texture"] = norm_tex
	vis["is_icon"] = true
	return vis


static func apply_creature_visual(target_node: CanvasItem, mon: Dictionary) -> Dictionary:
	if target_node != null and bool(mon.get("is_egg", false)):
		return _apply_fossil_egg_visual(target_node, mon)
	var form_id_cur := str(mon.get("current_form_id", "")).strip_edges().to_lower()
	var is_reg_leg_form := not form_id_cur.is_empty() and LegendaryFormManager.has_form(form_id_cur)
	var effective_key := resolve_effective_sprite_key(mon)
	if effective_key.begins_with("pack:") or effective_key in ["base:myth", "base:default", "procedural_reference", "procedural_badass", "procedural_tricore"]:
		return apply_sprite_option(target_node, mon, {"key":effective_key})
	if effective_key.begins_with("if_alt:") and SpriteRegistry.has_manifest_entry(SpriteRegistry.resolve_creature_key(mon)):
		return apply_sprite_option(target_node, mon, {"key":effective_key})
	if not effective_key.is_empty():
		# Resolve a legacy alias even if a deduplicated gallery only lists
		# its canonical key now.
		var options := get_available_sprites(mon, true)
		for opt in options:
			if str(opt.get("key", "")) == effective_key:
				return apply_sprite_option(target_node, mon, opt)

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
	var pair_key := "%s.%s" % [_normalize_species_slug(head_ref), _normalize_species_slug(body_ref)]
	if normalize_variant(variant) == VARIANT_BADASS and SpriteRegistry.has_manifest_entry(pair_key):
		return true
	if not _resolve_direct_custom_fusion_path(head_ref, body_ref, variant).is_empty():
		return true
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
			return MythArt.finish_local(stex, slug)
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
