shader_type canvas_item;

// Crisp Switch-Era Screen-Space Radial Power-Flex & Heat/Elemental Distortion Pulse
// Strictly preserves TEXTURE_FILTER_NEAREST (filter_nearest) with zero Gaussian blur!

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 focal_uv = vec2(0.50, 0.42);
uniform float pulse_progress : hint_range(0.0, 1.4) = 0.0;
uniform float pulse_strength : hint_range(0.0, 0.06) = 0.0;
uniform vec4 element_color : source_color = vec4(1.0, 0.44, 0.14, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.94, 0.68, 1.0);
uniform float heat_ripple : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 aspect = vec2(1.6, 1.0);
	vec2 delta = (uv - focal_uv) * aspect;
	float dist = length(delta);
	vec2 dir = dist > 0.0001 ? normalize(delta) : vec2(0.0, -1.0);

	// Expanding primary & secondary shockwave rings
	float ring_r = pulse_progress * 1.05;
	float ring_band = exp(-pow((dist - ring_r) / 0.085, 2.0));
	float inner_r = max(0.0, pulse_progress - 0.20) * 1.05;
	float inner_band = exp(-pow((dist - inner_r) / 0.065, 2.0)) * 0.60;
	float wave = ring_band + inner_band;

	// High-contrast crisp elemental rays emanating from the Legendary's roar
	float ang = atan(delta.y, delta.x);
	float rays = pow(max(0.0, 0.5 + 0.5 * sin(ang * 14.0 + TIME * 4.5)), 3.0);
	float ray_mask = smoothstep(0.08, 0.28, dist) * (1.0 - smoothstep(0.42, 0.95, dist));

	// Nearest-neighbor radial refraction + crisp volcanic/elemental heat ripple
	vec2 radial_off = dir * (wave * pulse_strength);
	vec2 ripple_off = vec2(
		sin(uv.y * 42.0 - TIME * 12.0 + dist * 16.0),
		cos(uv.x * 36.0 - TIME * 10.5)
	) * (0.0042 * heat_ripple * smoothstep(0.10, 0.55, dist));

	vec2 sample_uv = clamp(uv + radial_off + ripple_off, vec2(0.001), vec2(0.999));
	vec4 col = texture(screen_tex, sample_uv);

	// Crisp elemental rim energy along the shockwave ring + subtle radial speed streaks
	float energy = clamp(pulse_strength / 0.025, 0.0, 1.0);
	vec3 ring_glow = mix(element_color.rgb, core_color.rgb, clamp(ring_band * 0.72, 0.0, 1.0));
	col.rgb += ring_glow * (ring_band * 0.42 + inner_band * 0.24) * energy;
	col.rgb += core_color.rgb * rays * ray_mask * 0.22 * energy;

	// High-contrast cinematic elemental periphery darkening to focus the eye on the Legendary
	float vig = smoothstep(0.44, 0.96, dist);
	col.rgb = mix(col.rgb, col.rgb * (vec3(0.55) + element_color.rgb * 0.55), vig * 0.36 * energy);

	COLOR = col;
}
