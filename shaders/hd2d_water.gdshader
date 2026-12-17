shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// HD-2D Pixel-Art Reflective Water Shader (Octopath / BW2 Modernized Diorama)
// Combines crisp NEAREST pixel ripples with Fresnel sky reflection and sunlit water sparkles.

uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;
uniform vec2 uv_scale = vec2(4.0, 4.0);
uniform float step_fps = 5.0;
uniform vec3 deep_color : source_color = vec3(0.08, 0.34, 0.48);
uniform vec3 shallow_color : source_color = vec3(0.24, 0.68, 0.78);
uniform vec3 sky_reflect_color : source_color = vec3(0.78, 0.92, 1.0);
uniform float sparkle_strength : hint_range(0.0, 2.0) = 0.85;

void fragment() {
	float stepped_t = floor(TIME * step_fps) / step_fps;
	vec2 uv_a = UV * uv_scale + vec2(stepped_t * 0.10, sin(stepped_t * 1.3) * 0.04);
	vec2 uv_b = UV * (uv_scale * 1.35) + vec2(-stepped_t * 0.07, stepped_t * 0.05);

	vec3 tex_a = texture(water_tex, uv_a).rgb;
	vec3 tex_b = texture(water_tex, uv_b).rgb;
	float ripple = clamp((tex_a.b + tex_b.g) * 0.55, 0.0, 1.0);

	// Distance from pond/stream edge for crisp shallow shoreline rim
	vec2 edge_d = abs(UV - vec2(0.5)) * 2.0;
	float shore = smoothstep(0.76, 0.98, max(edge_d.x, edge_d.y));

	// Fresnel reflection factor for true HD-2D specular sheen
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	vec3 base_col = mix(deep_color, shallow_color, ripple * 0.75 + shore * 0.45);
	base_col = mix(base_col, sky_reflect_color, fresnel * 0.42);

	// Crisp pixel-stepped sun glints
	float glint_mask = step(0.84, fract(sin(dot(floor(uv_a * 24.0), vec2(12.9898, 78.233))) * 43758.5453 + stepped_t * 0.45));
	vec3 foam = vec3(0.86, 0.97, 1.0) * smoothstep(0.88, 0.99, max(edge_d.x, edge_d.y)) * 0.38;

	ALBEDO = base_col + foam;
	ROUGHNESS = 0.14;
	METALLIC = 0.20;
	SPECULAR = 0.72;
	EMISSION = sky_reflect_color * (glint_mask * 0.35 * sparkle_strength) + vec3(0.04, 0.14, 0.18);
}
