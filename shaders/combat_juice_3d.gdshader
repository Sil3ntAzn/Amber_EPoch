shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert, specular_disabled;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform float flip_x = 0.0;
uniform bool use_sprite_uv = false;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

uniform vec4 outline_color : source_color = vec4(0.10, 0.10, 0.14, 1.0);
uniform bool enable_outline = true;

uniform vec4 flash_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

uniform vec4 rage_color : source_color = vec4(0.95, 0.35, 0.12, 1.0);
uniform float rage_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float rage_pulse_speed = 6.0;

// AAA HD-2D Arena Ambient Grounding & 1px Directional Rim-Lighting (sunlight, lava, crystals, moonlight)
uniform vec3 env_ambient_tint : source_color = vec3(1.0, 0.98, 0.94);
// Preserve sprite midtones under saturated HD-2D directional lights.
uniform float palette_fill : hint_range(0.0, 1.0) = 0.0;
uniform float env_ambient_mix : hint_range(0.0, 0.55) = 0.12;
uniform float ground_ao_strength : hint_range(0.0, 0.30) = 0.12;
uniform vec3 rim_color : source_color = vec3(1.0, 0.92, 0.72);
uniform float rim_strength : hint_range(0.0, 1.4) = 0.36;
uniform vec2 rim_dir = vec2(0.70, -0.70);
uniform vec3 local_rim_color : source_color = vec3(1.0, 0.46, 0.16);
uniform float local_rim_strength : hint_range(0.0, 1.6) = 0.0;
uniform vec2 local_rim_dir = vec2(0.0, 1.0);

// Gen 5 stepped pixel-art idle motion (0=Grounded, 1=Wing-Flap, 2=Hover)
uniform int motion_mode : hint_range(0, 2) = 0;
uniform float speed : hint_range(0.5, 8.0) = 2.6;
uniform float fps_step : hint_range(4.0, 16.0) = 8.0;
uniform float strength_px : hint_range(0.0, 3.0) = 0.0;
uniform float phase_offset = 0.0;

void vertex() {
	// Y-axis fixed billboard matching HD2DSpriteBillboard Sprite3D orientation
	mat4 billboard = mat4(
		vec4(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z, 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z, 0.0),
		MODEL_MATRIX[3]
	);
	billboard[0] = normalize(billboard[0]) * length(MODEL_MATRIX[0]);
	billboard[1] = normalize(billboard[1]) * length(MODEL_MATRIX[1]);
	billboard[2] = normalize(billboard[2]) * length(MODEL_MATRIX[2]);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard;
}

void fragment() {
	vec2 uv = UV;
	if (flip_x > 0.5 && !use_sprite_uv) {
		uv.x = 1.0 - uv.x;
	}
	vec2 tex_sz = vec2(textureSize(sprite_tex, 0));
	vec2 px = 1.0 / max(tex_sz, vec2(1.0));

	vec2 sample_uv = uv;
	if (strength_px > 0.001) {
		float t = floor((TIME * speed + phase_offset) * fps_step) / fps_step;
		float wave = sin(t * 3.14159265);
		vec2 offset_px = vec2(0.0);
		if (motion_mode == 0) {
			float upper_mask = smoothstep(0.78, 0.45, uv.y);
			float chest_mask = smoothstep(0.75, 0.35, uv.y) * smoothstep(0.10, 0.35, uv.y);
			float side = sign(uv.x - 0.5);
			offset_px.y = round(wave * strength_px * upper_mask);
			offset_px.x = round(-wave * (strength_px * 0.6) * chest_mask * side);
		} else if (motion_mode == 1) {
			float dist_from_center = abs(uv.x - 0.5);
			float wing_mask = step(0.22, dist_from_center);
			offset_px.y = round(wave * (strength_px * 0.5)) + round(-wave * (strength_px * 1.5) * wing_mask);
		} else if (motion_mode == 2) {
			offset_px.y = round(wave * (strength_px * 1.5));
		}
		sample_uv = uv + offset_px * px;
	}
	if (sample_uv.x < 0.0 || sample_uv.x > 1.0 || sample_uv.y < 0.0 || sample_uv.y > 1.0) {
		discard;
	}

	vec4 tex = texture(sprite_tex, sample_uv);

	float neighbor_alpha = 0.0;
	if (enable_outline) {
		neighbor_alpha = max(neighbor_alpha, texture(sprite_tex, clamp(sample_uv + vec2(px.x, 0.0), vec2(0.0), vec2(1.0))).a);
		neighbor_alpha = max(neighbor_alpha, texture(sprite_tex, clamp(sample_uv + vec2(-px.x, 0.0), vec2(0.0), vec2(1.0))).a);
		neighbor_alpha = max(neighbor_alpha, texture(sprite_tex, clamp(sample_uv + vec2(0.0, px.y), vec2(0.0), vec2(1.0))).a);
		neighbor_alpha = max(neighbor_alpha, texture(sprite_tex, clamp(sample_uv + vec2(0.0, -px.y), vec2(0.0), vec2(1.0))).a);
	}

	float is_outline = step(0.1, neighbor_alpha) * (1.0 - step(0.1, tex.a));
	float out_alpha = max(tex.a, is_outline * outline_color.a);
	if (out_alpha < 0.45) {
		discard;
	}

	float pulse = 0.5 + 0.5 * sin(TIME * rage_pulse_speed);
	vec4 active_outline = mix(outline_color, rage_color, rage_intensity * (0.6 + 0.4 * pulse));

	vec3 body_rgb = tex.rgb * tint_color.rgb;
	// Ground into arena biome ambient lighting + subtle foot contact AO
	float foot_ao = 1.0 - smoothstep(0.80, 1.0, uv.y) * ground_ao_strength;
	body_rgb = body_rgb * mix(vec3(1.0), env_ambient_tint, env_ambient_mix) * foot_ao;

	// Crisp 1px directional Sun/Key + Local Arena Rim-Light (lava under-glow / storm-glass cyan / stadium gold)
	float fsign = flip_x > 0.5 ? -1.0 : 1.0;
	vec2 sdir = normalize(rim_dir + vec2(0.0001, 0.0));
	float a_sun = texture(sprite_tex, clamp(sample_uv + vec2(sdir.x * fsign, sdir.y) * px * 1.4, vec2(0.0), vec2(1.0))).a;
	float sun_edge = (1.0 - smoothstep(0.20, 0.60, a_sun)) * step(0.40, tex.a);
	vec3 rim_glow = rim_color * (sun_edge * rim_strength * 0.48);

	if (local_rim_strength > 0.01) {
		vec2 ldir = normalize(local_rim_dir + vec2(0.0001, 0.0));
		float a_loc = texture(sprite_tex, clamp(sample_uv + vec2(ldir.x * fsign, ldir.y) * px * 1.4, vec2(0.0), vec2(1.0))).a;
		float loc_edge = (1.0 - smoothstep(0.20, 0.60, a_loc)) * step(0.40, tex.a);
		float wrap_w = clamp(dot(normalize((uv - vec2(0.5)) * vec2(fsign, 1.0) + vec2(0.0001, 0.0)), ldir) * 0.5 + 0.5, 0.0, 1.0);
		rim_glow += local_rim_color * ((loc_edge * 0.68 + wrap_w * wrap_w * 0.09) * local_rim_strength * 0.46);
	}

	body_rgb += rim_glow;
	body_rgb = mix(body_rgb, rage_color.rgb, rage_intensity * 0.22 * pulse);
	body_rgb = mix(body_rgb, flash_color.rgb, flash_amount);

	vec3 final_rgb = mix(body_rgb, active_outline.rgb, is_outline);
	ALBEDO = final_rgb * (1.0 - palette_fill);
	EMISSION = final_rgb * palette_fill + rage_color.rgb * (rage_intensity * (0.28 + 0.35 * pulse) * max(is_outline, 0.25))
		+ flash_color.rgb * (flash_amount * 0.85)
		+ rim_glow * 0.16;
	ALPHA = out_alpha * tint_color.a;
}
