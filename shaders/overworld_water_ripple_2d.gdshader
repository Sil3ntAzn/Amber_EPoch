shader_type canvas_item;

// Nearest-neighbor pixel-art contoured water shader with shallow-to-deep tint,
// animated pixel ripple glints, and breathing shoreline foam.

uniform vec4 shallow_color : source_color = vec4(0.24, 0.68, 0.76, 1.0);
uniform vec4 deep_color : source_color = vec4(0.11, 0.38, 0.56, 1.0);
uniform vec4 foam_color : source_color = vec4(0.86, 0.97, 1.0, 0.92);
uniform vec4 glint_color : source_color = vec4(0.70, 0.94, 0.99, 0.65);
uniform vec2 pixel_size = vec2(76.0, 76.0);

void fragment() {
	// Quantize UV strictly to integer art pixels for crisp Gen 5 nearest-neighbor water
	vec2 px_coord = floor(UV * pixel_size);
	vec2 snapped_uv = (px_coord + vec2(0.5)) / pixel_size;

	// Mask encoding baked into pond texture:
	// R = water depth (0 = shore edge, 1 = deep core)
	// G = shoreline foam band weight (1 right along inner water bank)
	// B = ambient shadow / pier overhang darkening (0 = lit, 1 = cast shadow)
	// A = pond mask alpha
	vec4 mask = texture(TEXTURE, snapped_uv);
	if (mask.a < 0.05) {
		discard;
	}

	float depth = mask.r;
	float foam_band = mask.g;
	float cast_shade = mask.b;

	// Stepped 4-frame Gen 5 pixel wave clock (~0.32s per beat)
	float step_t = floor(TIME * 3.1);

	// Base shallow-to-deep water blend with subtle pixel dither band
	float dither = mod(px_coord.x + px_coord.y, 2.0) * 0.06;
	float depth_stepped = floor(clamp(depth + dither, 0.0, 1.0) * 4.0) / 4.0;
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, depth_stepped);

	// Crisp horizontal stepped pixel ripples drifting slowly across deeper water
	float row_hash = fract(sin(px_coord.y * 12.9898) * 43758.5453);
	float drift_x = mod(px_coord.x + step_t * (row_hash > 0.5 ? 1.0 : -1.0) + floor(row_hash * 11.0), 14.0);
	float row_band = mod(px_coord.y, 5.0);
	if (depth > 0.28 && cast_shade < 0.45 && row_band < 1.0 && drift_x >= 3.0 && drift_x <= 7.0) {
		col = mix(col, glint_color.rgb, glint_color.a * (0.45 + 0.55 * depth));
	}

	// Breathing pixel shoreline foam along the contoured bank
	float foam_pulse = 0.55 + 0.45 * sin(TIME * 2.4 + px_coord.x * 0.35 + px_coord.y * 0.25);
	float foam_thresh = 0.42 + (1.0 - foam_pulse) * 0.26;
	if (foam_band > foam_thresh) {
		col = mix(col, foam_color.rgb, foam_color.a * clamp((foam_band - foam_thresh) * 2.6, 0.35, 0.92));
	}

	// Apply crisp bridge / bank overhang shadow darkening onto water surface
	col *= mix(1.0, 0.54, cast_shade);

	COLOR = vec4(col, mask.a);
}
