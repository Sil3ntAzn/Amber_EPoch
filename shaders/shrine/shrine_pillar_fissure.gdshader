shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Fluted Volcanic Basalt Column with Glowing Molten Magma Fissures (TEXTURE_FILTER_NEAREST)

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D fissure_mask_tex : filter_nearest, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float emission_strength = 2.15;
uniform vec3 fissure_col : source_color = vec3(1.0, 0.56, 0.14);

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 col = texture(albedo_tex, uv).rgb;
	float fiss = texture(fissure_mask_tex, uv).r;
	float pulse = 0.84 + 0.16 * sin(TIME * 2.8 + uv.y * 9.0 + uv.x * 6.0);

	ALBEDO = col;
	ROUGHNESS = mix(0.86, 0.25, fiss);
	METALLIC = 0.12;
	EMISSION = mix(col, fissure_col, 0.65) * fiss * emission_strength * pulse;
}
