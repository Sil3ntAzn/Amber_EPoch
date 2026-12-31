shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert, specular_schlick_ggx;

// Crisp HD-2D Pixel-Art Anomaly Variant Shader for Sprite3D (BILLBOARD_FIXED_Y).
// Preserves TEXTURE_FILTER_NEAREST, 1px dark outlines, real 3D lighting & shadows,
// and works cleanly alongside is_shiny (is_shiny_boost) across all 5 Anomaly modes:
//   1 = ECLIPSE       (Shadow Lugia XD001 / Shadow Mewtwo: inverted obsidian-violet + crimson accents)
//   2 = PRIMAL_RIFT   (Primal Dialga: obsidian-navy hide + pulsing glowing amber-orange fracture veins)
//   3 = ARMORED       (Armored Mewtwo: brushed steel-titanium plating + suppressor cyan vents)
//   4 = CRYSTAL       (Crystal Onix: translucent aquamarine crystal facets + prismatic glints)
//   5 = UNIQUE_MORPH  (Notched-Crest / Relic-Marked: golden ancient crest markings + warm sheen)

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform int variant_mode = 1;
uniform float flip_x = 0.0;
uniform bool use_sprite_uv = false;
#include "res://shaders/hd2d_palette_feedback.gdshaderinc"
uniform float is_shiny_boost = 0.0;
uniform vec4 modulate_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	vec3 scale_v = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	vec3 cam_right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 up_v = vec3(0.0, 1.0, 0.0);
	vec3 cam_fwd = normalize(cross(cam_right, up_v));
	mat4 bb_model = mat4(
		vec4(cam_right * scale_v.x, 0.0),
		vec4(up_v * scale_v.y, 0.0),
		vec4(cam_fwd * scale_v.z, 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb_model;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 uv = UV;
	if (flip_x > 0.5 && !use_sprite_uv) {
		uv.x = 1.0 - uv.x;
	}
	vec4 tex = texture(albedo_tex, uv);
	if (tex.a < 0.50) {
		discard;
	}

	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 out_rgb = tex.rgb;
	vec3 out_emit = vec3(0.0);
	float out_rough = 0.86;
	float out_spec = 0.16;

	// Pixel-quantized UV for crisp pixel-art veins / armor bands / crystal facets
	vec2 px_uv = floor(uv * 48.0) / 48.0;

	// Check 4-neighbor alpha for crisp 1px interior rim accent
	vec2 ts = 1.0 / vec2(textureSize(albedo_tex, 0));
	float n_min = min(
		min(texture(albedo_tex, uv + vec2(ts.x, 0.0)).a, texture(albedo_tex, uv - vec2(ts.x, 0.0)).a),
		min(texture(albedo_tex, uv + vec2(0.0, ts.y)).a, texture(albedo_tex, uv - vec2(0.0, ts.y)).a)
	);
	float is_edge = step(n_min, 0.45);

	// Preserve 1px dark ink outlines untouched (except subtle variant rim glow)
	if (luma >= 0.16) {
		if (variant_mode == 1) {
			// ECLIPSE: Shadow Lugia / Shadow Mewtwo — inverted obsidian-indigo + glowing crimson/violet accents
			float inv_v = clamp(1.0 - luma, 0.0, 1.0);
			vec3 obsidian = mix(vec3(0.11, 0.08, 0.18), vec3(0.32, 0.18, 0.44), inv_v);
			// Warm/bright markings become sharp crimson-magenta shadow energy
			float warm_mask = smoothstep(0.62, 0.90, luma) + smoothstep(0.20, 0.55, tex.r - tex.b) * 0.65;
			vec3 crimson_violet = mix(vec3(0.76, 0.14, 0.42), vec3(1.0, 0.20, 0.28), clamp(warm_mask, 0.0, 1.0));
			out_rgb = mix(obsidian, crimson_violet, clamp(warm_mask * 0.72, 0.0, 0.85));
			float pulse = 0.55 + 0.45 * sin(TIME * 3.8 - uv.y * 6.0);
			out_emit = mix(vec3(0.46, 0.10, 0.72), vec3(0.96, 0.16, 0.28), warm_mask) * (0.28 + 0.30 * pulse) * step(0.42, warm_mask + is_edge * 0.6);
		} else if (variant_mode == 2) {
			// PRIMAL_RIFT: Primal Dialga — deep obsidian-navy body + glowing amber-orange fracture veins
			vec3 dark_navy = mix(vec3(0.08, 0.10, 0.18), vec3(0.24, 0.27, 0.40), luma);
			// Stepped pixel fracture lines
			float vein_wave = abs(sin(px_uv.x * 22.0 + px_uv.y * 14.0) + cos(px_uv.y * 26.0 - px_uv.x * 11.0));
			float vein_mask = smoothstep(0.24, 0.06, vein_wave) * step(0.24, luma);
			float core_mask = smoothstep(0.74, 0.94, luma);
			float rift_hi = clamp(vein_mask + core_mask * 0.85, 0.0, 1.0);
			vec3 amber_glow = mix(vec3(1.0, 0.46, 0.08), vec3(1.0, 0.84, 0.28), core_mask);
			out_rgb = mix(dark_navy, amber_glow, rift_hi * 0.88);
			float r_pulse = 0.65 + 0.35 * sin(TIME * 4.4 + px_uv.y * 9.0);
			out_emit = amber_glow * rift_hi * (0.65 + 0.45 * r_pulse);
		} else if (variant_mode == 3) {
			// ARMORED: Armored Mewtwo — brushed steel-titanium suppressor armor overlay + cyan vent lines
			float plate_band = step(0.32, px_uv.y) * step(px_uv.y, 0.78);
			float seam = smoothstep(0.04, 0.0, abs(fract(px_uv.y * 6.0) - 0.5));
			vec3 steel = mix(vec3(0.44, 0.50, 0.58), vec3(0.84, 0.89, 0.95), smoothstep(0.20, 0.88, luma));
			steel = mix(steel, vec3(0.22, 0.26, 0.33), seam * 0.75);
			float vent = smoothstep(0.035, 0.0, abs(fract(px_uv.x * 8.0 + 0.25) - 0.5)) * plate_band * step(0.55, luma);
			out_rgb = mix(tex.rgb * 0.85, steel, plate_band * 0.78);
			out_rgb = mix(out_rgb, vec3(0.32, 0.90, 1.0), vent * 0.85);
			out_emit = vec3(0.24, 0.84, 1.0) * vent * 0.75;
			out_rough = 0.42;
			out_spec = 0.52;
		} else if (variant_mode == 4) {
			// CRYSTAL: Crystal Onix — translucent aquamarine-diamond facets + prismatic shimmer
			float facet = hash21(floor(px_uv * 12.0));
			vec3 aqua = mix(vec3(0.34, 0.74, 0.88), vec3(0.88, 0.98, 1.0), clamp(luma * 0.85 + facet * 0.32, 0.0, 1.0));
			float prism_t = fract(px_uv.x * 1.6 - px_uv.y * 1.2 - TIME * 0.55);
			float glint = smoothstep(0.88, 0.95, prism_t) * smoothstep(1.0, 0.95, prism_t);
			vec3 rainbow = vec3(
				0.55 + 0.45 * sin(TIME * 2.5 + px_uv.x * 9.0),
				0.72 + 0.28 * sin(TIME * 2.5 + px_uv.y * 9.0 + 2.1),
				0.96
			);
			out_rgb = mix(aqua, rainbow, glint * 0.55);
			out_emit = mix(vec3(0.42, 0.90, 1.0), rainbow, glint) * (0.24 + glint * 0.65);
			out_rough = 0.26;
			out_spec = 0.72;
		} else if (variant_mode == 5) {
			// UNIQUE_MORPH: Notched-Crest / Relic-Marked companion — natural colors + golden ancient relic crest
			float crest_zone = step(px_uv.y, 0.42) * smoothstep(0.52, 0.84, luma);
			vec3 relic_gold = vec3(1.0, 0.84, 0.34);
			out_rgb = mix(tex.rgb, relic_gold, crest_zone * 0.52);
			float g_sheen = smoothstep(0.88, 0.96, fract(uv.x * 1.3 - uv.y * 0.8 - TIME * 0.35));
			out_emit = relic_gold * (crest_zone * 0.22 + g_sheen * 0.25);
		}
	}

	// Independent Shiny coexistence boost (warm golden highlight gleam when BOTH Shiny + Anomaly!)
	if (is_shiny_boost > 0.5 && luma >= 0.20) {
		float sh_diag = fract(uv.x * 1.5 - uv.y * 1.0 - TIME * 0.48);
		float sh_glint = smoothstep(0.89, 0.96, sh_diag) * smoothstep(1.0, 0.96, sh_diag);
		out_rgb = mix(out_rgb, vec3(1.0, 0.90, 0.48), 0.16);
		out_emit += vec3(1.0, 0.86, 0.34) * sh_glint * 0.42;
	}

	// Subtle crisp variant silhouette rim highlight
	if (is_edge > 0.5) {
		if (variant_mode == 1) {
			out_emit += vec3(0.68, 0.16, 0.88) * 0.38;
		} else if (variant_mode == 2) {
			out_emit += vec3(1.0, 0.52, 0.12) * 0.40;
		} else if (variant_mode == 3) {
			out_emit += vec3(0.52, 0.84, 1.0) * 0.22;
		} else if (variant_mode == 4) {
			out_emit += vec3(0.64, 0.96, 1.0) * 0.42;
		} else if (variant_mode == 5) {
			out_emit += vec3(1.0, 0.82, 0.32) * 0.28;
		}
	}

	vec3 rim = palette_rim(uv);
	ALBEDO = mix(clamp(out_rgb * modulate_color.rgb, vec3(0.0), vec3(1.0)), flash_color.rgb, flash_amount);
	EMISSION = out_emit + rim + flash_color.rgb * flash_amount * 0.35;
	ROUGHNESS = out_rough;
	SPECULAR = out_spec;
	ALPHA = tex.a * modulate_color.a;
	ALPHA_SCISSOR_THRESHOLD = 0.50;
}
