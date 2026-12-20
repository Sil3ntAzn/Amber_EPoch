shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// HD-2D Pixel-Art Reflective Water Shader (Octopath Traveler x BW2 Modernized Diorama)
// Deep emerald-teal coastal water with crisp NEAREST pixel ripples, subtle Fresnel sky reflection,
// and sunlit pixel glints — free of harsh rectangular UV border artifacts.

uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;
uniform vec2 uv_scale = vec2(4.0, 4.0);
uniform float step_fps = 5.0;
uniform vec3 deep_color : source_color = vec3(0.05, 0.25, 0.39);
uniform vec3 shallow_color : source_color = vec3(0.14, 0.50, 0.60);
uniform vec3 sky_reflect_color : source_color = vec3(0.68, 0.86, 0.94);
uniform float sparkle_strength : hint_range(0.0, 2.0) = 0.68;

void fragment() {
	float stepped_t = floor(TIME * step_fps) / step_fps;
	vec2 uv_a = UV * uv_scale + vec2(stepped_t * 0.08, sin(stepped_t * 1.2) * 0.03);
	vec2 uv_b = UV * (uv_scale * 1.38) + vec2(-stepped_t * 0.06, stepped_t * 0.045);

	vec3 tex_a = texture(water_tex, uv_a).rgb;
	vec3 tex_b = texture(water_tex, uv_b).rgb;
	float ripple = clamp((tex_a.b + tex_b.g) * 0.52, 0.0, 1.0);
	float caustic = smoothstep(0.60, 0.86, ripple);

	// Soft natural depth gradient (slightly brighter teal toward sunlit foreground bank)
	float shore_grad = clamp((UV.y - 0.55) / 0.45, 0.0, 1.0) * 0.32;

	// Controlled Fresnel reflection for authentic HD-2D water sheen without white-out
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 base_col = mix(deep_color, shallow_color, ripple * 0.62 + shore_grad);
	base_col += vec3(0.10, 0.20, 0.22) * caustic * 0.55;
	base_col = mix(base_col, sky_reflect_color, fresnel * 0.26);

	// Crisp pixel-stepped sun glints
	float glint_mask = step(0.89, fract(sin(dot(floor(uv_a * 22.0), vec2(12.9898, 78.233))) * 43758.5453 + stepped_t * 0.40));

	ALBEDO = base_col;
	ROUGHNESS = 0.16;
	METALLIC = 0.16;
	SPECULAR = 0.65;
	EMISSION = sky_reflect_color * (glint_mask * 0.28 * sparkle_strength) + vec3(0.02, 0.08, 0.12);
}
