shader_type canvas_item;

// Periodic metallic diagonal specular sheen for the Gen 5 Paleo-Tech title logo.
// Sweeps a crisp white/amber glint across opaque logo pixels every `sweep_period` seconds.

uniform float sweep_period : hint_range(1.0, 10.0) = 3.5;
uniform float sweep_duration : hint_range(0.15, 2.0) = 0.68;
uniform float band_width : hint_range(0.02, 0.40) = 0.13;
uniform float diagonal_tilt : hint_range(-2.0, 2.0) = 0.55;
uniform vec4 shine_color : source_color = vec4(1.0, 0.94, 0.72, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float shine_strength : hint_range(0.0, 2.0) = 1.15;
uniform float metallic_rim : hint_range(0.0, 0.6) = 0.14;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	if (base.a <= 0.02) {
		COLOR = base;
	} else {
		// Cycle position inside [0.0, sweep_period)
		float cycle_t = mod(TIME, sweep_period);
		float progress = clamp(cycle_t / max(0.05, sweep_duration), 0.0, 1.0);
		float active = step(cycle_t, sweep_duration);

		// Diagonal coordinate across the logo UV
		float diag = UV.x + UV.y * diagonal_tilt;
		float sweep_pos = mix(-0.45, 1.55 + abs(diagonal_tilt), progress);
		float dist = abs(diag - sweep_pos);

		// Primary amber-white metallic sheen + sharp white inner core
		float main_band = smoothstep(band_width, 0.0, dist);
		float inner_core = smoothstep(band_width * 0.34, 0.0, dist);
		// Trailing thin pixel reflection line
		float trail_band = smoothstep(band_width * 0.25, 0.0, abs(diag - (sweep_pos - band_width * 1.15))) * 0.45;

		// Subtle top-to-bottom metallic bevel highlight
		float bevel = (1.0 - UV.y) * metallic_rim;

		vec3 sheen = (shine_color.rgb * (main_band + trail_band) + core_color.rgb * inner_core * 0.85) * shine_strength * active;
		vec3 final_rgb = clamp(base.rgb + base.rgb * bevel + sheen, vec3(0.0), vec3(1.0));
		COLOR = vec4(final_rgb, base.a);
	}
}
