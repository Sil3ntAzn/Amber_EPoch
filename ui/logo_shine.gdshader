shader_type canvas_item;

// Refined diagonal metallic bevel glint for the Gen 5 Paleo-Tech title logo.
// Narrow, warm golden-white (#FFF6D6) sweep at restrained opacity (0.35-0.45)
// so it catches the metallic bevels without ever blinding or obscuring the letters.

uniform float sweep_period : hint_range(1.0, 10.0) = 4.2;
uniform float sweep_duration : hint_range(0.15, 2.0) = 0.78;
uniform float band_width : hint_range(0.015, 0.40) = 0.058;
uniform float diagonal_tilt : hint_range(-2.0, 2.0) = 0.55;
uniform vec4 shine_color : source_color = vec4(1.0, 0.965, 0.839, 1.0); // #FFF6D6
uniform vec4 core_color : source_color = vec4(1.0, 0.980, 0.902, 1.0);
uniform float shine_strength : hint_range(0.0, 2.0) = 0.40;
uniform float metallic_rim : hint_range(0.0, 0.6) = 0.10;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	if (base.a <= 0.02) {
		COLOR = base;
	} else {
		// Cycle position inside [0.0, sweep_period)
		float cycle_t = mod(TIME, sweep_period);
		float progress = clamp(cycle_t / max(0.05, sweep_duration), 0.0, 1.0);
		float active = step(cycle_t, sweep_duration);

		// Narrow diagonal coordinate across the logo UV
		float diag = UV.x + UV.y * diagonal_tilt;
		float sweep_pos = mix(-0.35, 1.45 + abs(diagonal_tilt), progress);
		float dist = abs(diag - sweep_pos);

		// Tight, subtle beveled metallic sheen + delicate hairline trailing reflection
		float main_band = smoothstep(band_width, 0.0, dist);
		float inner_core = smoothstep(band_width * 0.30, 0.0, dist);
		float trail_band = smoothstep(band_width * 0.22, 0.0, abs(diag - (sweep_pos - band_width * 1.25))) * 0.28;

		// Weight glint toward bright metallic bevels while keeping dark outlines sharp & legible
		float luma = dot(base.rgb, vec3(0.299, 0.587, 0.114));
		float bevel_catch = mix(0.28, 1.0, smoothstep(0.10, 0.62, luma));

		// Subtle top-to-bottom metallic bevel highlight
		float bevel = (1.0 - UV.y) * metallic_rim * bevel_catch;

		float glint_alpha = clamp((main_band * 0.78 + trail_band + inner_core * 0.24) * shine_strength * active * bevel_catch, 0.0, 0.48);
		vec3 glint_tint = mix(shine_color.rgb, core_color.rgb, inner_core * 0.5);
		vec3 lit_rgb = clamp(base.rgb + base.rgb * bevel, vec3(0.0), vec3(1.0));
		vec3 final_rgb = mix(lit_rgb, clamp(lit_rgb + glint_tint * 0.65, vec3(0.0), vec3(1.0)), glint_alpha);
		COLOR = vec4(final_rgb, base.a);
	}
}
