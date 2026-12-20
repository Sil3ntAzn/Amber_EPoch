shader_type canvas_item;

// 2D CanvasItem Shiny Palette Swap Shader matching ShinyPaletteSwap.gdshader 1:1.
// Preserves crisp TEXTURE_FILTER_NEAREST pixel grids and dark 1px outlines for Party, Summary, PC & Paleodex UI.

uniform bool use_curated_palette = false;
uniform vec3 shiny_shadow : source_color = vec3(0.086, 0.106, 0.180);
uniform vec3 shiny_midtone : source_color = vec3(0.118, 0.471, 0.910);
uniform vec3 shiny_highlight : source_color = vec3(0.471, 0.957, 1.0);
uniform float shiny_flash : hint_range(0.0, 1.0) = 0.0;
uniform float hue_shift : hint_range(-1.0, 1.0) = 0.28;
uniform float sat_mult : hint_range(0.0, 2.0) = 1.12;
uniform float val_mult : hint_range(0.4, 1.6) = 1.04;
uniform vec3 accent_tint : source_color = vec3(1.0, 0.84, 0.34);
uniform float accent_mix : hint_range(0.0, 0.85) = 0.24;
uniform float shimmer_strength : hint_range(0.0, 0.5) = 0.12;

// Optional Gen 5 stepped pixel-art idle motion (0=Grounded, 1=Wing-Flap, 2=Hover)
uniform int motion_mode : hint_range(0, 2) = 0;
uniform float speed : hint_range(0.5, 8.0) = 2.6;
uniform float fps_step : hint_range(4.0, 16.0) = 8.0;
uniform float strength_px : hint_range(0.0, 3.0) = 0.0;
uniform float phase_offset = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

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
	vec2 uv = UV;
	vec2 sample_uv = uv;
	if (strength_px > 0.001) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float t = floor((TIME * speed + phase_offset) * fps_step) / fps_step;
		float wave = sin(t * 3.14159265);
		vec2 offset_px = vec2(0.0);
		if (motion_mode == 0) {
			float upper_mask = smoothstep(0.78, 0.45, uv.y);
			float chest_mask = smoothstep(0.75, 0.35, uv.y) * smoothstep(0.10, 0.35, uv.y);
			float side = sign(uv.x - 0.5);
			offset_px.y = round(wave * strength_px * upper_mask);
			offset_px.x = round(-wave * (strength_px * 0.6) * chest_mask * side);
		} else if (motion_mode == 1) {
			float dist_from_center = abs(uv.x - 0.5);
			float wing_mask = step(0.22, dist_from_center);
			offset_px.y = round(wave * (strength_px * 0.5)) + round(-wave * (strength_px * 1.5) * wing_mask);
		} else if (motion_mode == 2) {
			offset_px.y = round(wave * (strength_px * 1.5));
		}
		sample_uv = uv + offset_px * px;
	}
	if (sample_uv.x < 0.0 || sample_uv.x > 1.0 || sample_uv.y < 0.0 || sample_uv.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec4 tex = texture(TEXTURE, sample_uv);
		if (tex.a < 0.05) {
			COLOR = vec4(0.0);
		} else {
			float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
			vec3 out_rgb = tex.rgb;
			if (use_curated_palette) {
				if (luma >= 0.12) {
					vec3 shadow_mid = mix(shiny_shadow, shiny_midtone, 0.32);
					vec3 mid_hi = mix(shiny_midtone, shiny_highlight, 0.32);
					if (luma < 0.42) {
						out_rgb = mix(shiny_shadow * 0.62, shadow_mid, smoothstep(0.12, 0.42, luma));
					} else if (luma < 0.74) {
						out_rgb = mix(shadow_mid, mid_hi, smoothstep(0.42, 0.74, luma));
					} else {
						out_rgb = mix(mid_hi, shiny_highlight, smoothstep(0.74, 1.0, luma));
					}
					float diag = fract(sample_uv.x * 1.4 - sample_uv.y * 0.9 - TIME * 0.42);
					float sheen = smoothstep(0.88, 0.96, diag) * smoothstep(1.0, 0.96, diag) * shimmer_strength;
					out_rgb = clamp(out_rgb + shiny_highlight * sheen, vec3(0.0), vec3(1.0));
				}
			} else if (luma >= 0.12) {
				vec3 hsv = rgb2hsv(tex.rgb);
				if (hsv.y > 0.08) {
					hsv.x = fract(hsv.x + hue_shift + 1.0);
					hsv.y = clamp(hsv.y * sat_mult, 0.0, 1.0);
					hsv.z = clamp(hsv.z * val_mult, 0.0, 1.0);
					vec3 shifted = hsv2rgb(hsv);
					float hi_mask = smoothstep(0.24, 0.85, luma);
					out_rgb = mix(shifted, accent_tint * (0.48 + 0.65 * luma), accent_mix * hi_mask);
				}
				float diag = fract(sample_uv.x * 1.4 - sample_uv.y * 0.9 - TIME * 0.42);
				float sheen = smoothstep(0.88, 0.96, diag) * smoothstep(1.0, 0.96, diag) * shimmer_strength;
				out_rgb = clamp(out_rgb + accent_tint * sheen, vec3(0.0), vec3(1.0));
			}
			if (shiny_flash > 0.001) {
				out_rgb = mix(out_rgb, vec3(1.0, 0.965, 0.769), shiny_flash);
			}
			vec4 final_col = vec4(out_rgb * COLOR.rgb, tex.a * COLOR.a);
			COLOR = mix(final_col, vec4(1.0, 1.0, 1.0, final_col.a), hit_flash);
		}
	}
}
