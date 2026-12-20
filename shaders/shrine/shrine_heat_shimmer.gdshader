shader_type canvas_item;

// Subtle Volcanic Screen-Space Heat Shimmer Post-Process
// Distorts rising warm air around the magma lake & braziers while preserving
// crisp pixel-art legibility on Groudon and keeping UI cleanly on top.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float shimmer_strength : hint_range(0.0, 0.01) = 0.0014;
uniform float shimmer_speed = 2.8;
uniform float shimmer_freq = 28.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	// Keep central boss focal zone subtly steadier so Groudon's pixel art stays razor crisp,
	// while ambient volcanic plumes around magma perimeter shimmer softly!
	float edge_weight = smoothstep(0.16, 0.62, length((uv - vec2(0.5, 0.40)) * vec2(1.1, 1.35)));
	float heat_mask = mix(0.28, 1.0, edge_weight);

	float wave_x = sin(uv.y * shimmer_freq - TIME * shimmer_speed + uv.x * 9.0);
	float wave_y = cos(uv.x * (shimmer_freq * 0.7) - TIME * (shimmer_speed * 0.85));
	vec2 offset = vec2(wave_x, wave_y * 0.45) * shimmer_strength * heat_mask;

	vec4 col = texture(screen_tex, clamp(uv + offset, vec2(0.001), vec2(0.999)));
	// Subtle warm golden atmospheric haze tint at extreme cavern periphery
	vec3 warm_air = vec3(1.0, 0.62, 0.28);
	col.rgb = mix(col.rgb, col.rgb * vec3(1.04, 0.99, 0.94) + warm_air * 0.018, edge_weight * 0.35);
	COLOR = col;
}
