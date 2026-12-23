shader_type spatial;
render_mode blend_mix, depth_draw_opaque, depth_prepass_alpha, cull_disabled;

// HD-2D Pixel-Art Foliage Wind-Sway & Foreground Occlusion Dither-Fade Shader
// Uses crisp nearest-neighbor pixel art, full directional lighting & shadow casting,
// anchored top-weighted vertex wind sway, and 4x4 Bayer pixel dither-fade whenever
// foreground canopy/trunk sits between the south-facing camera and the player/active alerts!

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float sway_speed = 1.65;
uniform float sway_strength = 0.085;
uniform float phase_offset = 0.0;
uniform float anchor_bottom = 1.0; // 1.0 = base anchored (reeds/canopy), 0.0 = top anchored (hanging vines)
uniform vec3 focus_world_pos = vec3(0.0, -999.0, 0.0);
uniform float occlude_fade_strength = 0.82;

varying vec3 v_world_pos;

float bayer4x4(vec2 frag_xy) {
	int x = int(mod(floor(frag_xy.x), 4.0));
	int y = int(mod(floor(frag_xy.y), 4.0));
	int idx = y * 4 + x;
	const float m[16] = float[16](
		 0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
		12.0/16.0,  4.0/16.0, 14.0/16.0,  6.0/16.0,
		 3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
		15.0/16.0,  7.0/16.0, 13.0/16.0,  5.0/16.0
	);
	return m[idx];
}

void vertex() {
	float weight = mix(UV.y, 1.0 - UV.y, anchor_bottom);
	weight = clamp(weight, 0.0, 1.0);
	float w_sq = weight * weight;
	float gust = sin(TIME * sway_speed + phase_offset + NODE_POSITION_WORLD.x * 0.45 + NODE_POSITION_WORLD.z * 0.35);
	float ripple = cos(TIME * (sway_speed * 1.7) + phase_offset * 1.3 + VERTEX.x * 2.2) * 0.35;
	VERTEX.x += (gust + ripple) * sway_strength * w_sq;
	VERTEX.z += gust * (sway_strength * 0.32) * w_sq;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.5) {
		discard;
	}

	// Foreground Canopy Occlusion Dither-Fade:
	// Camera looks north (-Z) from south (+Z) at ~35 deg pitch, so trees & trunks south of
	// focus_world_pos project up to ~5.6m north on screen. Smoothly dither-fade a crisp sightline
	// window whenever the player walks behind ANY tree trunk or canopy!
	if (focus_world_pos.y > -100.0 && occlude_fade_strength > 0.01) {
		float dz = v_world_pos.z - focus_world_pos.z;
		if (dz > 0.04 && dz < 6.0) {
			float dx = abs(v_world_pos.x - focus_world_pos.x);
			float cone_w = mix(1.22, 1.95, clamp(dz / 5.6, 0.0, 1.0));
			float horiz_f = 1.0 - smoothstep(cone_w * 0.44, cone_w, dx);
			float depth_f = smoothstep(0.04, 0.45, dz) * (1.0 - smoothstep(4.2, 6.0, dz));
			float fade = clamp(horiz_f * depth_f * max(occlude_fade_strength, 0.92), 0.0, 0.94);
			if (fade > 0.05 && bayer4x4(FRAGCOORD.xy * 0.5) < fade) {
				discard;
			}
		}
	}

	ALBEDO = tex.rgb * tint_color.rgb;
	ALPHA = tex.a * tint_color.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	SPECULAR = 0.12;
}
