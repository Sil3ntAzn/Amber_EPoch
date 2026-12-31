shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Multi-Tone Organic Meadow Ground Shader (Octopath Traveler x Pokemon HD-2D)
// Breaks up repeating grass tiles with organic world-space sunlit patches, deeper mossy glades,
// and pixel-quantized botanical grain while staying 100% crisp TEXTURE_FILTER_NEAREST.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 base_tint : source_color = vec4(0.64, 0.70, 0.52, 1.0);
uniform vec4 sunlit_tint : source_color = vec4(0.84, 0.88, 0.56, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.46, 0.56, 0.42, 1.0);
uniform vec2 uv_tile_scale = vec2(24.0, 18.0);
uniform float mineral_floor : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_val : hint_range(0.2, 1.0) = 0.94;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_t = UV * uv_tile_scale;
	vec3 tex_col = texture(albedo_tex, uv_t).rgb;

	// Snap world-space macro-noise to crisp pixel-art grid (16 texels per meter)
	vec2 wp = floor(v_world_pos.xz * 12.0) / 12.0;
	float n_macro = value_noise(wp * 0.17 + vec2(3.1, 7.4));
	float n_mid = value_noise(wp * 0.43 + vec2(11.7, 2.3));
	float blend = n_macro * 0.68 + n_mid * 0.32;

	// Subtle ordered 2x2 pixel dither across meadow biome tone boundaries!
	vec2 d_px = mod(floor(v_world_pos.xz * 14.0), 2.0);
	float dither = (d_px.x + d_px.y * 2.0 - 1.5) * 0.035;
	float b = clamp(blend + dither, 0.0, 1.0);

	vec3 patch_tint = mix(moss_tint.rgb, base_tint.rgb, smoothstep(0.18, 0.52, b));
	patch_tint = mix(patch_tint, sunlit_tint.rgb, smoothstep(0.56, 0.86, b));

	// Keep the seams in tinted cobbles legible under the night sky.
	tex_col = mix(tex_col, vec3(0.31) + tex_col * 0.54, mineral_floor);
	ALBEDO = tex_col * patch_tint * 1.48;
	EMISSION = ALBEDO * (0.14 * mineral_floor);
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
	SPECULAR = 0.08;
}
