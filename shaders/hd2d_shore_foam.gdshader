shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// AAA HD-2D Pixel-Art Animated Shoreline Foam & Pier Piling Ripple Rings
// Two-tier crisp pixel-stepped white seafoam crest + aqua under-foam lapping organically
// along piers, harbor walls, cliffs, and stepping stones.

uniform vec4 foam_color : source_color = vec4(0.90, 0.98, 1.0, 0.86);
uniform vec3 aqua_tint : source_color = vec3(0.46, 0.86, 0.96);
uniform float step_fps = 6.0;
uniform float mode_ring = 0.0; // 0.0 = shoreline foam strip, 1.0 = circular piling ripple ring
uniform float phase_offset = 0.0;

void fragment() {
	float t = floor((TIME + phase_offset) * step_fps) / step_fps;
	if (mode_ring > 0.5) {
		// Expanding pixel-stepped concentric water ripple rings around pier pilings & buoys
		vec2 p = (floor(UV * 28.0) + 0.5) / 28.0 - vec2(0.5);
		float r = length(p) * 2.0;
		float wave_a = fract(t * 0.42);
		float wave_b = fract(t * 0.42 + 0.5);
		float ring_a = smoothstep(0.11, 0.02, abs(r - mix(0.26, 0.94, wave_a))) * (1.0 - wave_a);
		float ring_b = smoothstep(0.11, 0.02, abs(r - mix(0.26, 0.94, wave_b))) * (1.0 - wave_b);
		float core = smoothstep(0.14, 0.02, abs(r - 0.28)) * 0.78;
		float mask = clamp(max(max(ring_a, ring_b), core), 0.0, 1.0);
		if (mask < 0.12) {
			discard;
		}
		ALBEDO = mix(aqua_tint, foam_color.rgb, clamp(core + ring_a * 0.7, 0.0, 1.0));
		ALPHA = mask * foam_color.a;
	} else {
		// Two-tier lapping pixel coastal foam band along shoreline & boardwalk edges
		vec2 puv = floor(UV * vec2(56.0, 12.0)) / vec2(56.0, 12.0);
		float crest_a = 0.26 + 0.15 * sin(puv.x * 18.0 + t * 2.2) + 0.08 * cos(puv.x * 36.0 - t * 1.5);
		float crest_b = 0.58 + 0.14 * cos(puv.x * 14.0 - t * 1.9);
		float line_a = step(abs(puv.y - crest_a), 0.14);
		float line_b = step(abs(puv.y - crest_b), 0.09) * 0.62;
		float under_glow = step(puv.y, crest_a + 0.18) * (1.0 - line_a) * 0.34;
		float shore_fade = 1.0 - smoothstep(0.76, 1.0, puv.y);
		float end_fade = smoothstep(0.0, 0.07, UV.x) * (1.0 - smoothstep(0.93, 1.0, UV.x));
		float mask = clamp((line_a + line_b + under_glow) * shore_fade * end_fade, 0.0, 1.0);
		if (mask < 0.12) {
			discard;
		}
		ALBEDO = mix(aqua_tint, foam_color.rgb, clamp(line_a + line_b * 0.7, 0.0, 1.0));
		ALPHA = mask * foam_color.a;
	}
}
