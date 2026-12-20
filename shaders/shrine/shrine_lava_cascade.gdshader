shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Volumetric Animated Lava Cascade Overflow Shader (UV scrolling + foaming crest/base + wave)

uniform sampler2D lava_tex : source_color, filter_nearest, repeat_enable;
uniform float scroll_speed = 0.68;
uniform float emission_strength = 2.65;
uniform vec3 foam_color : source_color = vec3(1.0, 0.94, 0.62);

void vertex() {
	// Subtle organic liquid ripple along the falling cascade ribbon
	float swell = sin(UV.y * 10.0 - TIME * 4.2 + UV.x * 6.0) * 0.028 * sin(UV.y * 3.14159);
	VERTEX += NORMAL * swell;
}

void fragment() {
	// Taper edges softly so the lava stream hugs the carved stone spillway cleanly
	float edge_mask = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	if (edge_mask < 0.08) {
		discard;
	}

	vec2 uv_a = vec2(UV.x * 1.0, UV.y * 1.4 - TIME * scroll_speed);
	vec2 uv_b = vec2(UV.x * 1.35 + 0.17, UV.y * 2.1 - TIME * (scroll_speed * 1.45));
	vec3 col_a = texture(lava_tex, uv_a).rgb;
	vec3 col_b = texture(lava_tex, uv_b).rgb;
	vec3 lava = mix(col_a, col_b, 0.36);

	// Bright molten foam crest at spill lip (top) and splashing foam into magma lake (bottom)
	float top_foam = smoothstep(0.16, 0.0, UV.y) * (0.65 + 0.35 * sin(TIME * 5.2 + UV.x * 14.0));
	float bot_foam = smoothstep(0.76, 1.0, UV.y) * (0.72 + 0.28 * sin(TIME * 6.8 - UV.x * 18.0));
	float foam = clamp(top_foam * 0.6 + bot_foam * 0.85, 0.0, 1.0);

	vec3 final_col = mix(lava, foam_color, foam * 0.72);
	ALBEDO = final_col;
	ROUGHNESS = 0.22;
	EMISSION = final_col * (emission_strength + foam * 1.15);
	ALPHA = edge_mask;
}
