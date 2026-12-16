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
	return VARIANT_REFERENCE if v == VARIANT_REFERENCE else VARIANT_BADASS


static func build_reversed_pair(head_ref: Variant, body_ref: Variant) -> Dictionary:
	return {
		"head_id": body_ref,
		"body_id": head_ref,
	}


static func get_available_variants(head_ref: Variant, body_ref: Variant) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	var badass_paths := PortedDexLoader.resolve_fusion_variant_paths(head_ref, body_ref, VARIANT_BADASS)
	if badass_paths.is_empty():
		slots.append({
			"variant": VARIANT_BADASS,
			"index": 0,
			"is_custom": false,
			"path": "procedural_badass_shader",
			"label": "BADASS (APEX SHADER)",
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

	var ref_paths := PortedDexLoader.resolve_fusion_variant_paths(head_ref, body_ref, VARIANT_REFERENCE)
	if ref_paths.is_empty():
		slots.append({
			"variant": VARIANT_REFERENCE,
			"index": 0,
			"is_custom": false,
			"path": "procedural_reference_shader",
			"label": "REFERENCE (CYBER SHADER)",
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

	# 1. Check custom Infinite Fusion sprite via Manifest + bounded LRU cache FIRST
	var custom_path: String = PortedDexLoader.resolve_fusion_sprite_path(
		head_ref, body_ref, alt_suffix, clean_var, clean_idx
	)
	if not custom_path.is_empty():
		var custom_tex: Texture2D = PortedDexLoader.get_texture_cached(custom_path)
		if custom_tex != null:
			return {
				"texture": custom_tex,
				"material": null,
				"is_custom_sprite": true,
				"source_path": custom_path,
				"variant": clean_var,
				"variant_index": clean_idx,
				"head_color": head_col,
				"body_color": body_col,
				"available_count": get_available_variants(head_ref, body_ref).size(),
			}

	# 2. Procedural Multi-Variant Shader Fallback using Body base sprite + Head elemental palette
	var body_tex: Texture2D = _resolve_base_texture(body_ref)
	if body_tex == null:
		body_tex = _resolve_base_texture(head_ref)

	var mat := ShaderMaterial.new()
	if clean_var == VARIANT_REFERENCE:
		mat.shader = _get_reference_shader()
		mat.set_shader_parameter("head_primary", head_col.lightened(0.18))
		mat.set_shader_parameter("head_secondary", head_sec)
		mat.set_shader_parameter("shiny_boost", 1.0 if is_shiny else 0.0)
	else:
		mat.shader = _get_badass_shader()
		mat.set_shader_parameter("head_primary", head_col)
		mat.set_shader_parameter("head_secondary", head_sec)
		mat.set_shader_parameter("apex_aura_color", Color(1.0, 0.72, 0.22, 1.0))
		mat.set_shader_parameter("swap_strength", 0.62)
		mat.set_shader_parameter("shiny_boost", 1.0 if is_shiny else 0.0)

	return {
		"texture": body_tex,
		"material": mat,
		"is_custom_sprite": false,
		"source_path": "procedural_%s_shader" % clean_var,
		"variant": clean_var,
		"variant_index": clean_idx,
		"head_color": head_col,
		"body_color": body_col,
		"available_count": get_available_variants(head_ref, body_ref).size(),
	}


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
		target_node.modulate = Color(1.16, 1.08, 0.72, 1.0)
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

	# 1. Check custom Triple Fusion PNG via Manifest + bounded LRU cache (unless unstable boss aura requested)
	var custom_paths := PortedDexLoader.resolve_triple_sprite_paths(species_refs)
	if not unstable and not custom_paths.is_empty():
		var chosen_path := custom_paths[clampi(clean_idx, 0, custom_paths.size() - 1)]
		var custom_tex := PortedDexLoader.get_texture_cached(chosen_path)
		if custom_tex != null:
			return {
				"texture": custom_tex,
				"material": null,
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

		# 1. All custom BADASS sprites (primary badass + numbered alts)
		var badass_paths := PortedDexLoader.resolve_fusion_variant_paths(h_id, b_id, VARIANT_BADASS)
		for i in range(badass_paths.size()):
			var p := badass_paths[i]
			options.append({
				"key": "badass:%d" % i,
				"label": "BADASS" if i == 0 else "ALT #%d (BADASS)" % (i + 1),
				"category": "BADASS" if i == 0 else "ALT",
				"texture_path": p,
				"artist": PortedDexLoader.get_manifest_sprite_artist(p),
			})

		# 2. All custom REFERENCE sprites
		var ref_paths := PortedDexLoader.resolve_fusion_variant_paths(h_id, b_id, VARIANT_REFERENCE)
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
			var custom_tex := PortedDexLoader.get_texture_cached(tex_path)
			if custom_tex != null:
				var c_vis := {
					"texture": custom_tex,
					"material": null,
					"is_custom_sprite": true,
					"is_triple": true,
					"source_path": tex_path,
					"variant": VARIANT_BADASS,
					"variant_index": maxi(0, int(opt_key.get_slice(":", 1))) if opt_key.contains(":") else 0,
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
				var c_vis := {
					"texture": custom_tex,
					"material": null,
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
	var tex: Texture2D = null
	if not tex_path.is_empty():
		tex = PortedDexLoader.get_texture_cached(tex_path)
	if tex == null:
		tex = _resolve_base_texture(sp_id)
	var u_vis := {
		"texture": tex,
		"material": null,
		"is_custom_sprite": not tex_path.is_empty(),
		"source_path": tex_path if not tex_path.is_empty() else sp_id,
		"variant": "",
		"variant_index": 0,
		"sprite_key": opt_key if not opt_key.is_empty() else "base:default",
	}
	_apply_visual_dict(target_node, u_vis, is_shiny)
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
	var body_tex: Texture2D = _resolve_base_texture(body_ref)
	if body_tex == null:
		body_tex = _resolve_base_texture(head_ref)

	var mat := ShaderMaterial.new()
	if clean_var == VARIANT_REFERENCE:
		mat.shader = _get_reference_shader()
		mat.set_shader_parameter("head_primary", head_col.lightened(0.18))
		mat.set_shader_parameter("head_secondary", head_sec)
		mat.set_shader_parameter("shiny_boost", 1.0 if is_shiny else 0.0)
	else:
		mat.shader = _get_badass_shader()
		mat.set_shader_parameter("head_primary", head_col)
		mat.set_shader_parameter("head_secondary", head_sec)
		mat.set_shader_parameter("apex_aura_color", Color(1.0, 0.72, 0.22, 1.0))
		mat.set_shader_parameter("swap_strength", 0.62)
		mat.set_shader_parameter("shiny_boost", 1.0 if is_shiny else 0.0)

	return {
		"texture": body_tex,
		"material": mat,
		"is_custom_sprite": false,
		"source_path": "procedural_%s_shader" % clean_var,
		"variant": clean_var,
		"variant_index": 0,
		"head_color": head_col,
		"body_color": body_col,
		"sprite_key": "procedural_%s" % clean_var,
	}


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
	if mat == null and is_shiny:
		target_node.modulate = Color(1.16, 1.08, 0.72, 1.0)
	else:
		target_node.modulate = Color.WHITE


static func apply_creature_visual(target_node: CanvasItem, mon: Dictionary) -> Dictionary:
	var effective_key := resolve_effective_sprite_key(mon)
	if not effective_key.is_empty():
		var options := get_available_sprites(mon)
		for opt in options:
			if str(opt.get("key", "")) == effective_key:
				return apply_sprite_option(target_node, mon, opt)
		# Handle explicit procedural keys even if somehow absent
		if effective_key == "procedural_badass" or effective_key == "procedural_reference" or effective_key == "procedural_tricore":
			return apply_sprite_option(target_node, mon, { "key": effective_key, "texture_path": "" })

	var is_shiny: bool = bool(mon.get("is_shiny", mon.get("shiny", false)))
	if bool(mon.get("is_triple_fused", false)):
		var t_ids: Array = mon.get("triple_species_ids", []) as Array
		var v_idx := maxi(0, int(mon.get("fusion_sprite_index", 0)))
		var unstable := bool(mon.get("is_unstable_chimera", false))
		return apply_triple_fusion_visual(target_node, t_ids, is_shiny, v_idx, unstable)
	if bool(mon.get("is_fused", false)):
		var h_id := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
		var b_id := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
		var variant := normalize_variant(str(mon.get("fusion_sprite_variant", VARIANT_BADASS)))
		var v_idx := maxi(0, int(mon.get("fusion_sprite_index", 0)))
		return apply_fusion_visual(target_node, h_id, b_id, is_shiny, "", variant, v_idx)

	var sp_id := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var tex := _resolve_base_texture(sp_id)
	var u_vis := {
		"texture": tex,
		"material": null,
		"is_custom_sprite": false,
		"source_path": sp_id,
		"variant": "",
		"variant_index": 0,
		"sprite_key": "base:default",
	}
	_apply_visual_dict(target_node, u_vis, is_shiny)
	return u_vis


static func has_custom_fusion_sprite(
	head_ref: Variant,
	body_ref: Variant,
	alt_suffix: String = "",
	variant: String = VARIANT_BADASS
) -> bool:
	return not PortedDexLoader.resolve_fusion_sprite_path(head_ref, body_ref, alt_suffix, variant, 0).is_empty()


static func _resolve_base_texture(species_ref: Variant) -> Texture2D:
	var ported_tex: Texture2D = PortedDexLoader.get_base_sprite(species_ref)
	if ported_tex != null:
		return ported_tex
	var slug := str(species_ref).strip_edges().to_lower()
	if slug.is_valid_int():
		var mapped := PortedDexLoader.get_species_id_for_dex(int(slug))
		if not mapped.is_empty():
			slug = mapped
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
		var t0 := str((types_raw as Array)[0])
		if MoveDatabase.TYPE_COLORS.has(t0):
			return MoveDatabase.TYPE_COLORS[t0] as Color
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
