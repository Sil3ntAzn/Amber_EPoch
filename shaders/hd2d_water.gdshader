shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// AAA HD-2D Pixel-Art Reflective Water Shader (Octopath Traveler II x Dragon Quest III HD-2D)
// Features crisp NEAREST pixel-stepped multi-layer wave ripples, luminous refracted caustics,
// mirrored sky/cloud & sun-band specular reflections, automatic lapping pixel shoreline foam
// along edges, and selective HDR sunlit pixel glints!

uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;
uniform vec2 uv_scale = vec2(4.0, 4.0);
uniform float step_fps = 6.0;
uniform vec3 deep_color : source_color = vec3(0.04, 0.22, 0.38);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.56, 0.68);
uniform vec3 sky_reflect_color : source_color = vec3(0.76, 0.90, 0.98);
uniform vec3 foam_color : source_color = vec3(0.90, 0.98, 1.0);
uniform float sparkle_strength : hint_range(0.0, 2.0) = 0.85;
uniform float shore_foam_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float stepped_t = floor(TIME * step_fps) / step_fps;
	// World-space quantized pixel grid (12 px/m matching Amber Epoch HD-2D scale) — 100% seamless across tiled strips!
	vec2 w_px = floor(v_world_pos.xz * 12.0) / 12.0;

	// Seamless world-space dual counter-drifting pixel ripple waves (zero row seams!)
	vec2 uv_a = v_world_pos.xz * 0.24 + vec2(stepped_t * 0.085, sin(stepped_t * 1.15 + w_px.x * 0.55) * 0.032);
	vec2 uv_b = v_world_pos.xz * 0.36 + vec2(-stepped_t * 0.065, stepped_t * 0.050);

	vec3 tex_a = texture(water_tex, uv_a).rgb;
	vec3 tex_b = texture(water_tex, uv_b).rgb;
	float ripple = clamp((tex_a.b + tex_b.g) * 0.54, 0.0, 1.0);

	// Crisp pixel-stepped sinusoidal swell + refracted underwater caustic lattice
	float swell = 0.5 + 0.5 * sin(w_px.x * 1.65 + w_px.y * 1.25 + stepped_t * 2.1);
	float caustic_raw = sin(w_px.x * 3.8 - stepped_t * 1.9) * cos(w_px.y * 3.2 + stepped_t * 1.5);
	float caustic = step(0.46, caustic_raw * 0.5 + ripple * 0.65);

	// Natural depth variation via broad world swell (plus optional border shallowing for standalone basins)
	float edge_dist = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float shallow_zone = (shore_foam_strength > 0.01) ? clamp(1.0 - smoothstep(0.0, 0.16, edge_dist), 0.0, 1.0) : 0.0;
	float depth_wave = 0.5 + 0.5 * sin(w_px.x * 0.34 - w_px.y * 0.26);
	float shore_grad = depth_wave * 0.26 + shallow_zone * 0.42;

	// HD-2D Fresnel + delicate stepped sky/cloud reflection shimmer ribbons (Octopath II coastal clarity!)
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float cloud_band = smoothstep(0.52, 0.86, sin(w_px.x * 0.44 + w_px.y * 0.30 + stepped_t * 0.34) * 0.5 + 0.5);
	float wave_crest = step(0.76, sin(w_px.x * 2.6 - stepped_t * 1.6 + sin(w_px.y * 1.8) * 1.2) * 0.5 + 0.5) * cloud_band;
	float reflect_streak = step(0.78, fract(sin(dot(floor(w_px * vec2(2.6, 6.5)), vec2(12.9898, 78.233))) * 43758.5453 + stepped_t * 0.22)) * cloud_band;

	vec3 base_col = mix(deep_color, shallow_color, clamp(ripple * 0.52 + swell * 0.22 + shore_grad, 0.0, 1.0));
	// Luminous turquoise pixel caustic veins
	base_col += vec3(0.10, 0.24, 0.28) * caustic * 0.46;
	// Subtle reflected sky/cloud shimmer + delicate wave crests
	base_col = mix(base_col, sky_reflect_color, clamp(fresnel * 0.30 + wave_crest * 0.14 + reflect_streak * 0.11, 0.0, 0.46));

	// Optional animated shoreline foam for standalone basins/waterfront planes
	float foam_mask = 0.0;
	if (shore_foam_strength > 0.01) {
		float foam_wave = 0.032 + 0.018 * sin(w_px.x * 3.6 + w_px.y * 3.2 + stepped_t * 2.4);
		float foam_crest = step(edge_dist, foam_wave) * shore_foam_strength;
		float foam_sub = step(abs(edge_dist - (foam_wave + 0.028)), 0.008) * 0.55 * shore_foam_strength;
		foam_mask = clamp(max(foam_crest, foam_sub), 0.0, 1.0);
		base_col = mix(base_col, foam_color, foam_mask * 0.84);
	}

	// Selective HDR sunlit pixel-stepped diamond glints (fine sparkling stars without clutter!)
	vec2 glint_cell = floor(v_world_pos.xz * 8.5 + vec2(stepped_t * 0.35, -stepped_t * 0.20));
	float glint_hash = fract(sin(dot(glint_cell, vec2(12.9898, 78.233))) * 43758.5453 + stepped_t * 0.42);
	float glint_mask = step(0.958, glint_hash) * (0.48 + 0.52 * swell);

	ALBEDO = base_col;
	ROUGHNESS = 0.14;
	METALLIC = 0.18;
	SPECULAR = 0.72;
	EMISSION = sky_reflect_color * (glint_mask * 1.45 * sparkle_strength)
		+ foam_color * (foam_mask * 0.18)
		+ vec3(0.01, 0.07, 0.12);
}
