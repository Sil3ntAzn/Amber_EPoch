shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

// Authentic Nintendo DS Pokemon Black 2 & White 2 stepped pixel-animated water shader.
uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;
uniform vec2 uv_scale = vec2(8.0, 8.0);
uniform float step_fps = 4.0;
uniform vec3 shallow_tint : source_color = vec3(0.92, 1.0, 1.0);
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float stepped_t = floor(TIME * step_fps) / step_fps;
	vec2 scroll = vec2(stepped_t * 0.14, sin(stepped_t * 1.4) * 0.03);
	vec4 tex = texture(water_tex, UV * uv_scale + scroll);
	vec3 col = tex.rgb * shallow_tint;
	col = mix(col, col * vec3(0.35, 0.55, 0.72), night_factor);
	ALBEDO = col;
}
