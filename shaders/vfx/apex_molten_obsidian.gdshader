shader_type canvas_item;

// Molten-Veined Obsidian Awakening Shader for Apex Anomaly Cutscene
// Preserves crisp TEXTURE_FILTER_NEAREST volcanic armor plate silhouettes while
// supercharging magma veins, chest fissures, and resonance lightning with animated flow.

uniform float surge_progress : hint_range(0.0, 1.0) = 0.8;
uniform float time_sec = 0.0;
uniform vec3 obsidian_dark : source_color = vec3(0.07, 0.07, 0.10);
uniform vec3 obsidian_plate : source_color = vec3(0.20, 0.19, 0.24);
uniform vec3 magma_deep : source_color = vec3(0.95, 0.34, 0.06);
uniform vec3 magma_bright : source_color = vec3(1.0, 0.86, 0.32);
uniform vec3 magma_core : source_color = vec3(1.0, 0.98, 0.82);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.15) {
		discard;
	}

	vec2 px = TEXTURE_PIXEL_SIZE;
	float a_l = texture(TEXTURE, UV + vec2(-px.x, 0.0)).a;
	float a_r = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
	float a_u = texture(TEXTURE, UV + vec2(0.0, -px.y)).a;
	float a_d = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
	float rim = clamp(1.0 - min(min(a_l, a_r), min(a_u, a_d)), 0.0, 1.0);

	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	// Detect warm golden-orange magma veins, glowing jaws, eyes & amber lightning arcs in artwork
	float warm_diff = tex.r - tex.b;
	float is_vein = smoothstep(0.14, 0.42, warm_diff) * smoothstep(0.28, 0.62, tex.r);
	// Detect cyan/blue resonance arcs around the creature & shift them into golden-amber lightning!
	float cool_diff = tex.b - tex.r;
	float is_arc = smoothstep(0.18, 0.48, cool_diff) * smoothstep(0.45, 0.82, tex.b);
	float energy_mask = clamp(is_vein + is_arc * 0.92, 0.0, 1.0);

	// Animated volcanic resonance wave radiating outward from chest core UV(0.44, 0.48)
	float dist_core = length(UV - vec2(0.44, 0.48));
	float pulse_wave = 0.5 + 0.5 * sin(dist_core * 22.0 - time_sec * 6.5);
	float awaken_sweep = smoothstep(dist_core - 0.18, dist_core + 0.12, surge_progress * 1.15);

	// Sculpted dark volcanic obsidian plates (never flat pitch black!)
	float plate_shade = smoothstep(0.08, 0.46, luma);
	vec3 plate_col = mix(obsidian_dark, obsidian_plate, plate_shade);
	// Subtle carved obsidian rim highlight catching the golden-orange volcanic backlight
	plate_col += vec3(0.95, 0.52, 0.14) * rim * (0.38 + 0.42 * surge_progress);

	// Glowing magma cracks & veins pulsing brightly through chest, limbs, and dorsal spines
	float vein_heat = clamp(0.45 + 0.55 * pulse_wave, 0.0, 1.0) * (0.55 + 0.45 * awaken_sweep);
	vec3 molten_col = mix(magma_deep, magma_bright, vein_heat);
	molten_col = mix(molten_col, magma_core, smoothstep(0.72, 1.0, luma * pulse_wave) * 0.65);

	// Secondary subtle procedural micro-cracks etched across dark obsidian torso plates
	float micro_fissure = sin(UV.x * 42.0 + sin(UV.y * 19.0) * 1.6) * cos(UV.y * 36.0 - UV.x * 11.0);
	float plate_crack = smoothstep(0.93, 0.99, micro_fissure) * (1.0 - energy_mask) * smoothstep(0.55, 0.12, dist_core) * surge_progress;

	vec3 final_rgb = mix(plate_col, molten_col * (1.18 + 0.30 * surge_progress), energy_mask);
	final_rgb += magma_bright * plate_crack * 0.72;

	COLOR = vec4(final_rgb, tex.a);
}
