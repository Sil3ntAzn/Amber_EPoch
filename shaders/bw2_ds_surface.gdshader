shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_disabled;

// Authentic Nintendo DS Pokemon Black 2 & White 2 (Gen 5) surface shader:
// Crisp nearest-neighbor filtering, UV tiling, soft DS shadow tint, and atmospheric horizon fog.
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec3 tint_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform vec3 night_tint : source_color = vec3(0.45, 0.58, 0.78);

void fragment() {
	vec4 tex = texture(albedo_tex, UV * uv_scale);
	if (tex.a < 0.1) {
		discard;
	}
	vec3 col = tex.rgb * tint_color;
	col = mix(col, col * night_tint, night_factor);
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
