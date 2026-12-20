shader_type canvas_item;

// 0 = Grounded Breathing | 1 = Wing-Flap / Upper Sway | 2 = Levitate / Hover
uniform int motion_mode : hint_range(0, 2) = 0;
uniform float speed : hint_range(0.5, 8.0) = 2.6;
uniform float fps_step : hint_range(4.0, 16.0) = 8.0; // Stepped Gen 5 animation cadence
uniform float strength_px : hint_range(0.0, 3.0) = 1.0;
uniform float phase_offset = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv = UV;

	// Step time to a crisp pixel-art frame rate
	float t = floor((TIME * speed + phase_offset) * fps_step) / fps_step;
	float wave = sin(t * 3.14159265);

	vec2 offset_px = vec2(0.0);

	if (motion_mode == 0) {
		// GROUNDED BREATHING: Anchor bottom 25% (feet), bob torso & subtly widen chest
		float upper_mask = smoothstep(0.78, 0.45, uv.y);
		float chest_mask = smoothstep(0.75, 0.35, uv.y) * smoothstep(0.10, 0.35, uv.y);
		float side = sign(uv.x - 0.5);

		offset_px.y = round(wave * strength_px * upper_mask);
		offset_px.x = round(-wave * (strength_px * 0.6) * chest_mask * side);
	}
	else if (motion_mode == 1) {
		// WING-FLAP: Subtle body bob + outer-wing vertical shear
		float dist_from_center = abs(uv.x - 0.5);
		float wing_mask = step(0.22, dist_from_center); // Outer left/right wing zones
		float body_bob = round(wave * (strength_px * 0.5));
		float wing_shift = round(-wave * (strength_px * 1.5) * wing_mask);

		offset_px.y = body_bob + wing_shift;
	}
	else if (motion_mode == 2) {
		// HOVER: Clean vertical levitation across the whole sprite
		offset_px.y = round(wave * (strength_px * 1.5));
	}

	vec2 sample_uv = uv + offset_px * px;

	// Discard out-of-bounds pixels to prevent edge smearing
	if (sample_uv.x < 0.0 || sample_uv.x > 1.0 || sample_uv.y < 0.0 || sample_uv.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec4 tex = texture(TEXTURE, sample_uv);
		COLOR = mix(tex, vec4(1.0, 1.0, 1.0, tex.a), hit_flash);
	}
}
