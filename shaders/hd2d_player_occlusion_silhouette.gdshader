shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;

// Crisp HD-2D Occluded Player Silhouette Shader
// Renders ONLY on pixels where the player sprite is behind a 3D tree, canopy, cliff, or building!
// Uses Godot 4 Forward+ reversed-Z depth buffer comparison so zero ghosting appears in open space.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec2 frame_uv_offset = vec2(0.0, 0.0);
uniform vec2 frame_uv_scale = vec2(0.25, 0.25);
uniform float flip_x = 0.0;
uniform vec4 fill_color : source_color = vec4(0.18, 0.24, 0.34, 0.56);
uniform vec4 outline_color : source_color = vec4(1.0, 0.84, 0.36, 0.92);

void vertex() {
	// Match Sprite3D BILLBOARD_FIXED_Y so the occlusion quad stays pixel-locked 1:1 to HD2DSprite3D.
	vec3 cam_back = MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
	vec3 cam_right = MAIN_CAM_INV_VIEW_MATRIX[0].xyz;
	vec3 bill_x = normalize(cross(vec3(0.0, 1.0, 0.0), cam_back));
	vec3 bill_z = normalize(cross(cam_right, vec3(0.0, 1.0, 0.0)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(bill_x, 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(bill_z, 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	vec2 local_uv = UV;
	if (flip_x > 0.5) {
		local_uv.x = 1.0 - local_uv.x;
	}
	vec2 uv = frame_uv_offset + local_uv * frame_uv_scale;
	vec4 tex = texture(albedo_tex, uv);
	if (tex.a < 0.45) {
		discard;
	}

	// Compare fragment depth against opaque scene depth (Forward+ reversed-Z: closer = larger depth).
	float scene_depth = texture(depth_tex, SCREEN_UV).r;
	// Only draw where existing scene geometry is STRICTLY in front of the player!
	if (FRAGCOORD.z >= scene_depth - 0.00018) {
		discard;
	}

	// Crisp 1px pixel-art silhouette rim detection inside the active sprite cell
	vec2 px = 1.0 / vec2(textureSize(albedo_tex, 0));
	vec2 cell_min = frame_uv_offset + px * 0.5;
	vec2 cell_max = frame_uv_offset + frame_uv_scale - px * 0.5;
	float a_l = texture(albedo_tex, clamp(uv - vec2(px.x, 0.0), cell_min, cell_max)).a;
	float a_r = texture(albedo_tex, clamp(uv + vec2(px.x, 0.0), cell_min, cell_max)).a;
	float a_u = texture(albedo_tex, clamp(uv - vec2(0.0, px.y), cell_min, cell_max)).a;
	float a_d = texture(albedo_tex, clamp(uv + vec2(0.0, px.y), cell_min, cell_max)).a;
	float min_nb = min(min(a_l, a_r), min(a_u, a_d));
	bool is_rim = (min_nb < 0.45);

	// Blend softly with original sprite hue so your character stays instantly recognizable behind trees!
	vec3 tint_body = mix(tex.rgb, fill_color.rgb, 0.42);
	ALBEDO = is_rim ? outline_color.rgb : tint_body;
	ALPHA = is_rim ? outline_color.a : fill_color.a;
}
