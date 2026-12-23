shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, depth_prepass_alpha;

// AAA HD-2D Grounded Sprite Shader (Octopath Traveler II / Dragon Quest III HD-2D)
// Enforces crisp TEXTURE_FILTER_NEAREST + ALPHA_CUT with zero shadow-map acne on pixel faces,
// while dynamically grounding every character, NPC, follower, and creature into the 3D scene via:
//   1) Environment ambient tint & subtle foot-to-ground AO grounding (zero "pasted-on sticker" look!)
//   2) 1px pixel-accurate directional Sun/Moon edge rim-lighting along light-facing silhouettes
//   3) 1px dynamic local light rim-lighting (lava under-glow, campfires, lanterns, crystals!)

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec2 frame_uv_offset = vec2(0.0, 0.0);
uniform vec2 frame_uv_scale = vec2(1.0, 1.0);
uniform float flip_x = 0.0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

// Environment ambient grounding (blends cleanly with daylight, sunset, moonlight, volcanic, ice)
uniform vec3 env_ambient_tint : source_color = vec3(1.0, 0.98, 0.94);
uniform float env_ambient_mix : hint_range(0.0, 0.65) = 0.14;
uniform float ground_ao_strength : hint_range(0.0, 0.35) = 0.14;

// Directional Sun / Moon 1px silhouette rim-light
uniform vec3 sun_rim_color : source_color = vec3(1.0, 0.92, 0.72);
uniform float sun_rim_strength : hint_range(0.0, 1.5) = 0.38;
uniform vec2 sun_rim_dir = vec2(0.70, -0.70); // UV space: +X right, -Y top

// Dynamic Local Light 1px rim-light (lava glow, campfires, lanterns, glowing crystals!)
uniform vec3 local_rim_color : source_color = vec3(1.0, 0.56, 0.22);
uniform float local_rim_strength : hint_range(0.0, 1.8) = 0.0;
uniform vec2 local_rim_dir = vec2(0.0, 1.0); // UV space: +Y bottom (e.g., lava under-glow)

// Hit / emote flash support
uniform vec4 flash_color : source_color = vec4(1.0, 0.98, 0.90, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	// Fixed-Y upright billboard matching Sprite3D.BILLBOARD_FIXED_Y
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

float sample_atlas_alpha(vec2 uv_pt, vec2 cell_min, vec2 cell_max) {
	if (uv_pt.x < cell_min.x || uv_pt.x > cell_max.x || uv_pt.y < cell_min.y || uv_pt.y > cell_max.y) {
		return 0.0;
	}
	return texture(albedo_tex, uv_pt).a;
}

void fragment() {
	// Sprite3D natively computes UV inside the active [frame_uv_offset .. frame_uv_offset + frame_uv_scale]
	// sub-rect and applies flip_h directly in vertex UV!
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.48) {
		discard;
	}

	vec2 full_sz = max(vec2(textureSize(albedo_tex, 0)), vec2(1.0));
	vec2 full_px = 1.0 / full_sz;
	vec2 cell_min = frame_uv_offset + full_px * 0.25;
	vec2 cell_max = frame_uv_offset + frame_uv_scale - full_px * 0.25;
	vec2 cell_uv = clamp((UV - frame_uv_offset) / max(frame_uv_scale, vec2(0.0001)), vec2(0.0), vec2(1.0));

	// Directional 1px edge detection (true silhouette pixels facing sun/moon or nearby lava/crystal!)
	vec2 sdir = normalize(sun_rim_dir + vec2(0.0001, 0.0));
	float flip_sign = flip_x > 0.5 ? -1.0 : 1.0;
	vec2 s_off = vec2(sdir.x * flip_sign, sdir.y) * full_px;
	float a_sun_n = sample_atlas_alpha(UV + s_off, cell_min, cell_max);
	float a_sun_n2 = sample_atlas_alpha(UV + s_off * 1.8, cell_min, cell_max);
	float sun_edge = clamp((1.0 - smoothstep(0.25, 0.65, a_sun_n)) * 0.80 + (1.0 - smoothstep(0.25, 0.65, a_sun_n2)) * 0.35, 0.0, 1.0);
	// Slightly favor upper silhouette pixels for natural overhead key-light bounce
	sun_edge *= mix(0.55, 1.15, clamp(1.0 - cell_uv.y, 0.0, 1.0));

	float local_edge = 0.0;
	float local_wrap = 0.0;
	if (local_rim_strength > 0.01) {
		vec2 ldir = normalize(local_rim_dir + vec2(0.0001, 0.0));
		vec2 l_off = vec2(ldir.x * flip_sign, ldir.y) * full_px;
		float a_loc_n = sample_atlas_alpha(UV + l_off, cell_min, cell_max);
		float a_loc_n2 = sample_atlas_alpha(UV + l_off * 2.0, cell_min, cell_max);
		local_edge = clamp((1.0 - smoothstep(0.25, 0.65, a_loc_n)) * 0.85 + (1.0 - smoothstep(0.25, 0.65, a_loc_n2)) * 0.40, 0.0, 1.0);
		// Soft directional wrap across the side facing the local light (e.g., warm lava glow rising from feet!)
		vec2 screen_cell = vec2(flip_x > 0.5 ? (1.0 - cell_uv.x) : cell_uv.x, cell_uv.y);
		float side_w = clamp(dot(normalize(screen_cell - vec2(0.5) + vec2(0.0001, 0.0)), ldir) * 0.5 + 0.5, 0.0, 1.0);
		local_wrap = side_w * side_w * 0.28;
	}

	// Subtle ground-contact darkening on bottom 16% of sprite so feet root into the contact shadow
	float foot_ao = 1.0 - smoothstep(0.80, 1.0, cell_uv.y) * ground_ao_strength;

	// Apply environment ambient tint (multiplies gently so white shirts & skin harmonize with night/lava/dusk!)
	vec3 rgb = tex.rgb * tint_color.rgb;
	vec3 env_lit = rgb * mix(vec3(1.0), env_ambient_tint, env_ambient_mix);
	env_lit *= foot_ao;

	// Layer crisp pixel sun/moon rim + dynamic local rim (lava, lantern, crystal, campfire)
	vec3 rim_add = sun_rim_color * (sun_edge * sun_rim_strength * 0.42);
	rim_add += local_rim_color * ((local_edge * 0.62 + local_wrap) * local_rim_strength * 0.55);

	vec3 final_rgb = mix(env_lit + rim_add, flash_color.rgb, flash_amount);
	ALBEDO = final_rgb;
	ALPHA = tex.a * tint_color.a;
	ALPHA_SCISSOR_THRESHOLD = 0.48;
}
