shader_type spatial;
render_mode blend_mix, depth_draw_opaque, depth_prepass_alpha, cull_disabled;

// AAA HD-2D Pixel-Art Foliage Wind-Sway, Rolling Gust Wave, Player Brush-Parting
// & Foreground Canopy Bayer Dither-Fade Shader (Octopath Traveler II / DQ3 HD-2D)
// Preserves crisp TEXTURE_FILTER_NEAREST pixel edges and full directional sunlight & shadow casting.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec3 sun_tip_tint : source_color = vec3(1.10, 1.12, 0.94);
uniform float sway_speed = 1.75;
uniform float sway_strength = 0.095;
uniform float phase_offset = 0.0;
uniform float anchor_bottom = 1.0; // 1.0 = base anchored (tall grass/reeds/trees), 0.0 = top anchored (hanging vines)
uniform float billboard_y = 0.0;   // 1.0 = fixed-Y upright billboard (tall grass tufts)
uniform vec3 focus_world_pos = vec3(0.0, -999.0, 0.0);
uniform float occlude_fade_strength = 0.82;
uniform float brush_part_strength = 0.24; // Gentle grass parting when player walks through!

varying vec3 v_world_pos;
varying float v_tip_weight;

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
	v_tip_weight = weight;

	// Traveling world-space wind gust wave + fine leaf flutter
	float gust_wave = sin(TIME * (sway_speed * 0.65) + NODE_POSITION_WORLD.x * 0.26 + NODE_POSITION_WORLD.z * 0.20);
	float gust_boost = 0.72 + 0.48 * (gust_wave * 0.5 + 0.5);
	float sway_a = sin(TIME * sway_speed + phase_offset + NODE_POSITION_WORLD.x * 0.48 + NODE_POSITION_WORLD.z * 0.36);
	float sway_b = cos(TIME * (sway_speed * 1.85) + phase_offset * 1.3 + VERTEX.x * 2.4) * 0.32;

	vec3 v_mod = VERTEX;
	v_mod.x += (sway_a + sway_b) * sway_strength * gust_boost * w_sq;
	v_mod.z += sway_a * (sway_strength * 0.34) * gust_boost * w_sq;

	// Subtle player-proximity brush parting for tall grass & reeds
	if (brush_part_strength > 0.005 && focus_world_pos.y > -100.0) {
		vec2 to_tuft = NODE_POSITION_WORLD.xz - focus_world_pos.xz;
		float dist = length(to_tuft);
		if (dist < 1.35 && dist > 0.01) {
			float push = (1.0 - smoothstep(0.15, 1.35, dist)) * brush_part_strength * w_sq;
			vec2 pdir = to_tuft / dist;
			v_mod.x += pdir.x * push;
			v_mod.z += pdir.y * push;
			v_mod.y -= push * 0.22;
		}
	}

	VERTEX = v_mod;
	if (billboard_y > 0.5) {
		mat4 bb = mat4(
			vec4(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z, 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z, 0.0),
			MODEL_MATRIX[3]
		);
		bb[0] = normalize(bb[0]) * length(MODEL_MATRIX[0]);
		bb[1] = normalize(bb[1]) * length(MODEL_MATRIX[1]);
		bb[2] = normalize(bb[2]) * length(MODEL_MATRIX[2]);
		MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.5) {
		discard;
	}

	// Foreground Canopy Occlusion Dither-Fade:
	// Smoothly dither-fade a crisp sightline window whenever the player walks behind ANY tree trunk or canopy!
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

	// Subtle sunlit upper-leaf highlight & darker rooted base for rich HD-2D botanical depth
	vec3 leaf_col = tex.rgb * tint_color.rgb * mix(vec3(0.88, 0.90, 0.92), sun_tip_tint, smoothstep(0.25, 0.95, v_tip_weight));
	ALBEDO = leaf_col;
	ALPHA = tex.a * tint_color.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.14;
}
