shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert, specular_schlick_ggx;

// HD-2D Crisp Pixel-Art Shiny Palette Swap Shader for Sprite3D (BILLBOARD_FIXED_Y).
// Preserves TEXTURE_FILTER_NEAREST, 1px dark outlines (low luminance pixels stay ink-dark),
// real 3D directional lighting & shadow casting, and deterministic species-keyed alternate palettes.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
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
uniform float flip_x = 0.0;
uniform bool use_sprite_uv = false;
#include "res://shaders/hd2d_palette_feedback.gdshaderinc"
uniform float shimmer_strength : hint_range(0.0, 0.5) = 0.14;
uniform float sheen_progress : hint_range(-0.5, 1.5) = -0.5;
uniform vec4 modulate_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float unshaded_ambient_bypass : hint_range(0.0, 1.0) = 0.0;
uniform float brightness_lift : hint_range(0.8, 1.3) = 1.0;

// Gen 5 stepped pixel-art idle motion (0=Grounded, 1=Wing-Flap, 2=Hover)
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

void vertex() {
	// BILLBOARD_FIXED_Y matching Sprite3D HD-2D diorama facing while preserving node scale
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
	vec2 sample_uv = uv;
	if (strength_px > 0.001) {
		vec2 tex_sz = vec2(textureSize(albedo_tex, 0));
		vec2 px = 1.0 / max(tex_sz, vec2(1.0));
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
		discard;
	}
	vec4 tex = texture(albedo_tex, sample_uv);
	if (tex.a < 0.50) {
		discard;
	}
	vec2 tex_sz_s = vec2(textureSize(albedo_tex, 0));
	vec2 px_s = 1.0 / max(tex_sz_s, vec2(1.0));
	// Convert linear albedo_tex back to perceptual sRGB so outline & 3-zone luma cutoffs
	// match 2D bw2_pixel_idle.gdshader (0.12 / 0.42 / 0.74) pixel-for-pixel!
	vec3 srgb_rgb = pow(max(tex.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	vec3 hsv_check = rgb2hsv(srgb_rgb);
	float luma = dot(srgb_rgb, vec3(0.299, 0.587, 0.114));
	vec3 out_rgb = tex.rgb;
	// Preserve crisp 1px dark outlines (luma < 0.12) untouched
	if (use_curated_palette) {
		if (luma >= 0.12) {
			vec3 shadow_mid = mix(shiny_shadow, shiny_midtone, 0.36);
			vec3 mid_hi = mix(shiny_midtone, shiny_highlight, 0.36);
			if (luma < 0.42) {
				float t0 = smoothstep(0.12, 0.42, luma);
				out_rgb = mix(shiny_shadow * 0.65, shadow_mid, t0);
			} else if (luma < 0.74) {
				float t1 = smoothstep(0.42, 0.74, luma);
				out_rgb = mix(shadow_mid, mid_hi, t1);
			} else {
				float t2 = smoothstep(0.74, 1.0, luma);
				out_rgb = mix(mid_hi, shiny_highlight, t2);
			}
		}
	} else if (luma >= 0.12 && hsv_check.y > 0.08) {
		vec3 hsv = hsv_check;
		hsv.x = fract(hsv.x + hue_shift + 1.0);
		hsv.y = clamp(hsv.y * sat_mult, 0.0, 1.0);
		hsv.z = clamp(hsv.z * val_mult, 0.0, 1.0);
		vec3 shifted_srgb = hsv2rgb(hsv);
		vec3 shifted = pow(max(shifted_srgb, vec3(0.0)), vec3(2.2));
		// Blend accent tint preferentially onto highlights / midtones
		float hi_mask = smoothstep(0.24, 0.85, luma);
		out_rgb = mix(shifted, accent_tint * (0.48 + 0.65 * luma), accent_mix * hi_mask);
	}
	// Pixel-snapped diagonal golden sheen sweep (when animated -0.5 -> 1.5) + subtle sheen pulse
	vec2 snapped_uv = floor(sample_uv / px_s) * px_s;
	float diag_sweep = (snapped_uv.x + snapped_uv.y) * 0.5;
	float sheen_band = step(abs(diag_sweep - sheen_progress), 0.045);
	out_rgb = mix(out_rgb, vec3(1.0, 0.94, 0.65), sheen_band * 0.65);
	// Entry shiny glint pulse toward warm cream-gold (#FFF6C4)
	if (shiny_flash > 0.001) {
		out_rgb = mix(out_rgb, vec3(1.0, 0.965, 0.769), shiny_flash);
	}
	float diag = fract(sample_uv.x * 1.4 - sample_uv.y * 0.9 - TIME * 0.42);
	float sheen = smoothstep(0.88, 0.96, diag) * smoothstep(1.0, 0.96, diag) * shimmer_strength;
	vec3 lit_rgb = clamp(out_rgb * modulate_color.rgb * brightness_lift, vec3(0.0), vec3(1.12));
	vec3 base_albedo = mix(lit_rgb, vec3(1.0), hit_flash);
	base_albedo = mix(base_albedo, flash_color.rgb, flash_amount);
	ALBEDO = mix(base_albedo, vec3(0.0), unshaded_ambient_bypass);
	EMISSION = base_albedo * unshaded_ambient_bypass + accent_tint * sheen * step(0.20, luma) + vec3(1.0, 0.94, 0.65) * (sheen_band * 0.35) + vec3(1.0, 0.965, 0.769) * (shiny_flash * 0.55) + vec3(hit_flash * 0.85) + palette_rim(sample_uv) + flash_color.rgb * flash_amount * 0.35;
	ROUGHNESS = 0.86;
	SPECULAR = 0.14;
	ALPHA = tex.a * modulate_color.a;
	ALPHA_SCISSOR_THRESHOLD = 0.50;
}
