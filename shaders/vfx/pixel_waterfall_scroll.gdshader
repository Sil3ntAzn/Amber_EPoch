shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Crisp TEXTURE_FILTER_NEAREST Scrolling Prehistoric Waterfall Shimmer Overlay
// Zero blur, zero boxy edges: renders animated sunset-lit cascading water streaks & foam
// seamlessly over the pixel-art terraced cliff waterfalls!

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform float scroll_speed = 0.72;
uniform float foam_shimmer = 0.30;
uniform vec4 tint_color : source_color = vec4(1.0, 0.90, 0.74, 0.44);

void fragment() {
	float edge_x = smoothstep(0.0, 0.24, UV.x) * smoothstep(1.0, 0.76, UV.x);
	float edge_y = smoothstep(0.0, 0.14, UV.y) * smoothstep(1.0, 0.84, UV.y);
	float mask = edge_x * edge_y;
	if (mask < 0.05) {
		discard;
	}
	vec2 uv_flow = vec2(UV.x, UV.y * 1.85 - TIME * scroll_speed);
	vec2 uv_foam = vec2(UV.x * 1.15 + 0.12, UV.y * 2.6 - TIME * (scroll_speed * 1.38));
	vec4 col_a = texture(albedo_tex, uv_flow);
	vec4 col_b = texture(albedo_tex, uv_foam);
	float luma_a = dot(col_a.rgb, vec3(0.3, 0.55, 0.15));
	float luma_b = dot(col_b.rgb, vec3(0.3, 0.55, 0.15));
	// Highlight cascading white-gold foam ribbons without washing out the pixel cliff water beneath
	float streak = smoothstep(0.54, 0.92, luma_a * 0.65 + luma_b * 0.45);
	float top_lip = smoothstep(0.18, 0.0, UV.y) * 0.35;
	float bot_mist = smoothstep(0.78, 1.0, UV.y) * (0.45 + 0.35 * sin(TIME * 6.5 + UV.x * 14.0));
	vec3 rgb = mix(tint_color.rgb * 0.95, vec3(1.0, 0.96, 0.86), clamp(streak * 0.75 + top_lip + bot_mist * foam_shimmer, 0.0, 1.0));
	float alpha_out = clamp((streak * 0.78 + top_lip * 0.35 + bot_mist * 0.42) * tint_color.a * mask, 0.0, 0.62);
	if (alpha_out < 0.03) {
		discard;
	}
	ALBEDO = rgb;
	ALPHA = alpha_out;
}
