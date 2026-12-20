shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Dual-Layer Slowly Flowing Volcanic Magma Lake Shader (TEXTURE_FILTER_NEAREST)

uniform sampler2D magma_tex : source_color, filter_nearest, repeat_enable;
uniform float uv_tiling = 7.5;
uniform float drift_speed = 0.032;
uniform float emission_strength = 1.95;

void fragment() {
	vec2 base_uv = UV * uv_tiling;
	vec2 uv1 = base_uv + vec2(TIME * drift_speed, TIME * drift_speed * 0.65);
	vec2 uv2 = base_uv * 1.35 - vec2(TIME * drift_speed * 0.75, -TIME * drift_speed * 0.55);

	vec3 c1 = texture(magma_tex, uv1).rgb;
	vec3 c2 = texture(magma_tex, uv2).rgb;
	vec3 magma = mix(c1, c2, 0.38);

	// Glowing thermal surge veins
	float luma = dot(magma, vec3(0.299, 0.587, 0.114));
	float hot = smoothstep(0.22, 0.85, luma);
	float pulse = 0.90 + 0.10 * sin(TIME * 1.9 + base_uv.x * 0.9 - base_uv.y * 0.7);

	ALBEDO = magma * 0.92;
	ROUGHNESS = mix(0.88, 0.20, hot);
	EMISSION = magma * hot * emission_strength * pulse;
}
