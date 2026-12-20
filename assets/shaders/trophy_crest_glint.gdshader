shader_type canvas_item;

// Pixel-snapped periodic metallic sheen & 4-point specular sparkle shader
// for earned Kindle Isles Apex Crests (preserves TEXTURE_FILTER_NEAREST crispness).

uniform float phase_offset = 0.0;
uniform float hover_boost : hint_range(0.0, 1.0) = 0.0;
uniform float sheen_period = 4.4;
uniform float sparkle_intensity : hint_range(0.0, 1.0) = 0.85;
uniform vec4 glint_color : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform vec2 sparkle_uv = vec2(0.70, 0.25);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		COLOR = tex;
	} else {
		// Snap UV to the exact 24x24 pixel art grid so sheen stays 100% pixel-crisp
		vec2 px_size = max(vec2(1.0), 1.0 / max(TEXTURE_PIXEL_SIZE, vec2(0.0001)));
		vec2 snapped_uv = (floor(UV * px_size) + vec2(0.5)) / px_size;

		// Periodic diagonal metallic sweep
		float cycle = fract((TIME + phase_offset) / max(sheen_period, 0.5));
		// Active sweep during the first 28% of each cycle
		float sweep_t = cycle / 0.28;
		float sheen = 0.0;
		if (sweep_t <= 1.0) {
			float diag = snapped_uv.x * 0.78 + snapped_uv.y * 0.52;
			float band_pos = mix(-0.22, 1.55, sweep_t);
			float dist = abs(diag - band_pos);
			// Crisp stepped pixel band (core + soft outer edge)
			float core = 1.0 - step(0.065, dist);
			float rim = (1.0 - step(0.145, dist)) * 0.42;
			sheen = max(core, rim);
		}

		// Subtle 4-point pixel sparkle twinkle near the crest's specular corner
		float twinkle_wave = max(0.0, sin((TIME * 2.8 + phase_offset * 3.1)));
		float twinkle_peak = pow(twinkle_wave, 6.0) * sparkle_intensity;
		vec2 sp_px = floor(sparkle_uv * px_size);
		vec2 cur_px = floor(UV * px_size);
		vec2 d = abs(cur_px - sp_px);
		float is_center = step(d.x + d.y, 0.5);
		float is_arm = step(max(d.x, d.y), 1.5) * step(min(d.x, d.y), 0.5);
		float sparkle = max(is_center, is_arm * 0.65) * twinkle_peak;

		// Hover / Focus warm golden museum gleam
		float hover_sheen = hover_boost * (0.14 + 0.14 * (1.0 - snapped_uv.y));

		float total_glint = clamp(sheen * 0.62 + sparkle * 0.85 + hover_sheen, 0.0, 0.92);
		vec3 final_rgb = mix(tex.rgb, glint_color.rgb, total_glint * 0.72) + glint_color.rgb * (sheen * 0.22 + sparkle * 0.35);
		COLOR = vec4(clamp(final_rgb, vec3(0.0), vec3(1.0)), tex.a) * COLOR;
	}
}
