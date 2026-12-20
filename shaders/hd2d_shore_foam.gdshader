shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// HD-2D Pixel-Art Animated Shoreline Foam & Pier Piling Ripple Rings
// Renders stepped pixel-art foam lines lapping gently against banks, cliffs, and pier pilings.

uniform vec4 foam_color : source_color = vec4(0.86, 0.96, 1.0, 0.78);
uniform float step_fps = 5.0;
uniform float mode_ring = 0.0; // 0.0 = shoreline foam strip, 1.0 = circular piling ripple ring
uniform float phase_offset = 0.0;

void fragment() {
	float t = floor((TIME + phase_offset) * step_fps) / step_fps;
	if (mode_ring > 0.5) {
		// Expanding pixel-stepped water ripple ring around pier pilings & stepping stones
		vec2 p = (floor(UV * 24.0) + 0.5) / 24.0 - vec2(0.5);
		float r = length(p) * 2.0;
		float wave_a = fract(t * 0.42);
		float wave_b = fract(t * 0.42 + 0.5);
		float ring_a = smoothstep(0.11, 0.02, abs(r - mix(0.28, 0.92, wave_a))) * (1.0 - wave_a);
		float ring_b = smoothstep(0.11, 0.02, abs(r - mix(0.28, 0.92, wave_b))) * (1.0 - wave_b);
		float core = smoothstep(0.14, 0.02, abs(r - 0.30)) * 0.70;
		float mask = clamp(max(max(ring_a, ring_b), core), 0.0, 1.0);
		if (mask < 0.12) {
			discard;
		}
		ALBEDO = foam_color.rgb;
		ALPHA = mask * foam_color.a;
	} else {
		// Lapping pixel-stepped coastal foam band along shoreline & cliff bases
		vec2 puv = floor(UV * vec2(48.0, 10.0)) / vec2(48.0, 10.0);
		float crest_a = 0.28 + 0.14 * sin(puv.x * 18.0 + t * 2.1) + 0.08 * cos(puv.x * 34.0 - t * 1.4);
		float crest_b = 0.62 + 0.14 * cos(puv.x * 14.0 - t * 1.8);
		float line_a = step(abs(puv.y - crest_a), 0.13);
		float line_b = step(abs(puv.y - crest_b), 0.09) * 0.55;
		float shore_fade = 1.0 - smoothstep(0.75, 1.0, puv.y);
		float end_fade = smoothstep(0.0, 0.08, UV.x) * (1.0 - smoothstep(0.92, 1.0, UV.x));
		float mask = clamp((line_a + line_b) * shore_fade * end_fade, 0.0, 1.0);
		if (mask < 0.12) {
			discard;
		}
		ALBEDO = foam_color.rgb;
		ALPHA = mask * foam_color.a;
	}
}
