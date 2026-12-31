shader_type canvas_item;

// --- Gen 5 Pixel-Snapped Idle ---
uniform int motion_mode : hint_range(0, 2) = 0; // 0=Breathing, 1=Wing-Flap, 2=Hover
uniform float speed : hint_range(0.5, 8.0) = 2.6;
uniform float fps_step : hint_range(4.0, 16.0) = 8.0;
uniform float strength_px : hint_range(0.0, 3.0) = 1.0;
uniform float phase_offset = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float combat_flash_amount = 0.0;
uniform vec4 combat_flash_color : source_color = vec4(1.0);
uniform float rim_strength = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0);
uniform vec2 rim_dir = vec2(-1.0, -1.0);
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}
uniform float rgb_slice_px : hint_range(0.0, 4.0) = 0.0; // Pixel-snapped horizontal glitch slice offset

// --- Shiny Palette-Shift & 3-Zone Curated Palette ---
uniform bool is_shiny = false;
uniform bool use_curated_palette = false;
uniform vec3 shiny_shadow : source_color = vec3(0.086, 0.106, 0.180);
uniform vec3 shiny_midtone : source_color = vec3(0.118, 0.471, 0.910);
uniform vec3 shiny_highlight : source_color = vec3(0.471, 0.957, 1.0);
uniform float shiny_flash : hint_range(0.0, 1.0) = 0.0;
uniform float shiny_hue_shift : hint_range(0.0, 1.0) = 0.35; // Deterministic per species (mainline fallback)
uniform float shiny_sat_boost : hint_range(-0.5, 0.5) = 0.18;
uniform float shiny_val_boost : hint_range(-0.3, 0.3) = 0.06;
uniform float sheen_progress : hint_range(-0.5, 1.5) = -0.5; // Animate -0.5 -> 1.5 on entry

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv = UV;

	// 1. Stepped Gen 5 Idle Displacement
	float t = floor((TIME * speed + phase_offset) * fps_step) / fps_step;
	float wave = sin(t * 3.14159265);
	vec2 offset_px = vec2(0.0);

	if (motion_mode == 0) {
		float upper_mask = smoothstep(0.78, 0.45, uv.y);
		float chest_mask = smoothstep(0.75, 0.35, uv.y) * smoothstep(0.10, 0.35, uv.y);
		offset_px.y = round(wave * strength_px * upper_mask);
		offset_px.x = round(-wave * (strength_px * 0.6) * chest_mask * sign(uv.x - 0.5));
	} else if (motion_mode == 1) {
		float wing_mask = step(0.22, abs(uv.x - 0.5));
		offset_px.y = round(wave * (strength_px * 0.5)) + round(-wave * (strength_px * 1.5) * wing_mask);
	} else if (motion_mode == 2) {
		offset_px.y = round(wave * (strength_px * 1.5));
	}

	vec2 sample_uv = uv + offset_px * px;

	if (sample_uv.x < 0.0 || sample_uv.x > 1.0 || sample_uv.y < 0.0 || sample_uv.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec4 tex = texture(TEXTURE, sample_uv);
		vec3 col = tex.rgb;
		float out_alpha = tex.a;

		// 1b. Brief Pixel-Snapped Horizontal RGB Glitch Slice (Ultra Rift Entry Stage 2)
		if (rgb_slice_px > 0.01) {
			float band_sign = mix(-1.0, 1.0, step(0.5, fract(floor(sample_uv.y / px.y) / 6.0)));
			float shift = round(rgb_slice_px) * band_sign;
			vec2 r_uv = clamp(sample_uv + vec2(shift * px.x, 0.0), vec2(0.0), vec2(1.0));
			vec2 b_uv = clamp(sample_uv - vec2(shift * px.x, 0.0), vec2(0.0), vec2(1.0));
			vec4 r_tex = texture(TEXTURE, r_uv);
			vec4 b_tex = texture(TEXTURE, b_uv);
			col.r = mix(col.r, r_tex.r, step(0.1, r_tex.a));
			col.b = mix(col.b, b_tex.b, step(0.1, b_tex.a));
			out_alpha = max(out_alpha, max(r_tex.a, b_tex.a) * 0.85);
		}

		// 2. Shiny Palette-Shift (3-Zone Curated Palette or High-Contrast Mainline Hue+Sat Boost)
		// Strictly preserves pure dark pixel outlines (luma < 0.12) and alpha untouched.
		if (is_shiny && out_alpha > 0.1) {
			float luma = dot(col, vec3(0.299, 0.587, 0.114));
			if (use_curated_palette) {
				if (luma >= 0.12) {
					vec3 shadow_mid = mix(shiny_shadow, shiny_midtone, 0.32);
					vec3 mid_hi = mix(shiny_midtone, shiny_highlight, 0.32);
					if (luma < 0.42) {
						float t0 = smoothstep(0.12, 0.42, luma);
						col = mix(shiny_shadow * 0.62, shadow_mid, t0);
					} else if (luma < 0.74) {
						float t1 = smoothstep(0.42, 0.74, luma);
						col = mix(shadow_mid, mid_hi, t1);
					} else {
						float t2 = smoothstep(0.74, 1.0, luma);
						col = mix(mid_hi, shiny_highlight, t2);
					}
				}
			} else {
				vec3 hsv = rgb2hsv(col);
				if (luma >= 0.12 && hsv.y > 0.08) {
					hsv.x = fract(hsv.x + shiny_hue_shift);
					hsv.y = clamp(hsv.y + shiny_sat_boost, 0.0, 1.0);
					hsv.z = clamp(hsv.z + shiny_val_boost, 0.0, 1.0);
					col = hsv2rgb(hsv);
				}
			}

			// Optional pixel-snapped diagonal golden sheen sweep
			vec2 snapped_uv = floor(sample_uv / px) * px;
			float diag = (snapped_uv.x + snapped_uv.y) * 0.5;
			float sheen_band = step(abs(diag - sheen_progress), 0.045);
			col = mix(col, vec3(1.0, 0.94, 0.65), sheen_band * 0.65);

			// Entry shiny glint pulse toward warm cream-gold (#FFF6C4)
			if (shiny_flash > 0.001) {
				col = mix(col, vec3(1.0, 0.965, 0.769), shiny_flash);
			}
		}

		// 3. Hit Flash
		float lit_edge = 1.0 - smoothstep(0.2, 0.65, texture(TEXTURE, sample_uv + rim_dir * px).a);
		col = mix(col, rim_color.rgb, lit_edge * rim_strength * 0.85);
		col = mix(col, combat_flash_color.rgb, combat_flash_amount);
		COLOR = vec4(mix(col, vec3(1.0), hit_flash), out_alpha) * vertex_tint;
	}
}
