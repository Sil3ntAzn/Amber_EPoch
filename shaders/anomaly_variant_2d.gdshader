shader_type canvas_item;

// Crisp 2D Pixel-Art Anomaly Variant Shader for Paleodex, Party Cards & Summary Screens.
// Preserves TEXTURE_FILTER_NEAREST and 1px dark outlines across all 5 Anomaly modes.

uniform int variant_mode = 1;
uniform float is_shiny_boost = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 out_rgb = tex.rgb;
	vec2 px_uv = floor(UV * 48.0) / 48.0;

	if (luma >= 0.16) {
		if (variant_mode == 1) {
			float inv_v = clamp(1.0 - luma, 0.0, 1.0);
			vec3 obsidian = mix(vec3(0.11, 0.08, 0.18), vec3(0.32, 0.18, 0.44), inv_v);
			float warm_mask = smoothstep(0.62, 0.90, luma) + smoothstep(0.20, 0.55, tex.r - tex.b) * 0.65;
			vec3 crimson_violet = mix(vec3(0.76, 0.14, 0.42), vec3(1.0, 0.22, 0.30), clamp(warm_mask, 0.0, 1.0));
			out_rgb = mix(obsidian, crimson_violet, clamp(warm_mask * 0.72, 0.0, 0.85));
		} else if (variant_mode == 2) {
			vec3 dark_navy = mix(vec3(0.08, 0.10, 0.18), vec3(0.24, 0.27, 0.40), luma);
			float vein_wave = abs(sin(px_uv.x * 22.0 + px_uv.y * 14.0) + cos(px_uv.y * 26.0 - px_uv.x * 11.0));
			float vein_mask = smoothstep(0.24, 0.06, vein_wave) * step(0.24, luma);
			float core_mask = smoothstep(0.74, 0.94, luma);
			float rift_hi = clamp(vein_mask + core_mask * 0.85, 0.0, 1.0);
			vec3 amber_glow = mix(vec3(1.0, 0.46, 0.08), vec3(1.0, 0.86, 0.30), core_mask);
			out_rgb = mix(dark_navy, amber_glow, rift_hi * 0.88);
		} else if (variant_mode == 3) {
			float plate_band = step(0.32, px_uv.y) * step(px_uv.y, 0.78);
			float seam = smoothstep(0.04, 0.0, abs(fract(px_uv.y * 6.0) - 0.5));
			vec3 steel = mix(vec3(0.44, 0.50, 0.58), vec3(0.84, 0.89, 0.95), smoothstep(0.20, 0.88, luma));
			steel = mix(steel, vec3(0.22, 0.26, 0.33), seam * 0.75);
			float vent = smoothstep(0.035, 0.0, abs(fract(px_uv.x * 8.0 + 0.25) - 0.5)) * plate_band * step(0.55, luma);
			out_rgb = mix(tex.rgb * 0.85, steel, plate_band * 0.78);
			out_rgb = mix(out_rgb, vec3(0.32, 0.90, 1.0), vent * 0.85);
		} else if (variant_mode == 4) {
			float facet = hash21(floor(px_uv * 12.0));
			vec3 aqua = mix(vec3(0.34, 0.74, 0.88), vec3(0.90, 0.99, 1.0), clamp(luma * 0.85 + facet * 0.32, 0.0, 1.0));
			float prism_t = fract(px_uv.x * 1.6 - px_uv.y * 1.2 - TIME * 0.55);
			float glint = smoothstep(0.88, 0.95, prism_t) * smoothstep(1.0, 0.95, prism_t);
			out_rgb = mix(aqua, vec3(1.0, 0.96, 1.0), glint * 0.55);
		} else if (variant_mode == 5) {
			float crest_zone = step(px_uv.y, 0.42) * smoothstep(0.52, 0.84, luma);
			out_rgb = mix(tex.rgb, vec3(1.0, 0.84, 0.34), crest_zone * 0.52);
		}
	}

	if (is_shiny_boost > 0.5 && luma >= 0.20) {
		out_rgb = mix(out_rgb, vec3(1.0, 0.90, 0.48), 0.16);
	}

	COLOR = vec4(clamp(out_rgb * COLOR.rgb, vec3(0.0), vec3(1.0)), tex.a * COLOR.a);
}
