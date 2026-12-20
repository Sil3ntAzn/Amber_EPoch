shader_type canvas_item;

// Seamless Element-Tinted Radial Flash-Wipe (Roar-to-Battle Transition, zero cut to black void!)
// Pixel-crisp radial burst expanding from focal_uv in white-gold + element_color.

uniform vec2 focal_uv = vec2(0.50, 0.44);
uniform float wipe_progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 element_color : source_color = vec4(1.0, 0.44, 0.14, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.80, 1.0);
uniform float global_alpha : hint_range(0.0, 1.0) = 1.0;
uniform bool reveal_iris_mode = false;

void fragment() {
	// Snap UV to logical pixel grid (384x240) so radial rays stay crisp 16-bit HD-2D!
	vec2 px_uv = floor(UV * vec2(384.0, 240.0)) / vec2(384.0, 240.0);
	vec2 aspect = vec2(1.6, 1.0);
	vec2 delta = (px_uv - focal_uv) * aspect;
	float dist = length(delta);
	float ang = atan(delta.y, delta.x);

	// Stepped jagged starburst spikes expanding radially from the Legendary's roar
	float spike = 0.14 * sin(ang * 12.0 + wipe_progress * 6.0) + 0.08 * cos(ang * 20.0 - wipe_progress * 9.0);
	float radius = wipe_progress * 1.48;
	float edge = dist - (radius + spike * (1.0 - wipe_progress * 0.65));

	if (reveal_iris_mode) {
		// Seamless battle arrival reveal: center is crystal clear while jagged molten energy rays
		// dissolve outward across the perimeter!
		float outside = step(0.0, edge);
		float rim_glow = (1.0 - smoothstep(-0.12, 0.16, abs(edge))) * 0.88;
		vec3 col_rgb = mix(element_color.rgb, core_color.rgb, clamp(rim_glow, 0.0, 1.0));
		float a = clamp(max(outside * 0.72, rim_glow * 0.82) * global_alpha, 0.0, 1.0);
		COLOR = vec4(col_rgb, a);
	} else {
		// Hard-edged pixel-art inner flash + molten element rim
		float inside = 1.0 - step(0.0, edge);
		float rim = (1.0 - smoothstep(-0.18, 0.04, edge)) * smoothstep(-0.28, -0.04, edge);
		float core_w = 1.0 - smoothstep(0.0, max(0.08, radius * 0.72), dist);

		vec3 fill_col = mix(element_color.rgb, core_color.rgb, clamp(core_w + wipe_progress * 0.55, 0.0, 1.0));
		vec3 final_rgb = mix(element_color.rgb * 1.25, fill_col, inside);
		float alpha = clamp(max(inside, rim * 0.92) * global_alpha, 0.0, 1.0);

		COLOR = vec4(final_rgb, alpha);
	}
}
