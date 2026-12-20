shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

// Crisp TEXTURE_FILTER_NEAREST 3D Billboard Sprite Shader for Legendary Power-Flex Silhouette Flare!
// Drives the 2-frame pure white-gold power-flare + crackling elemental pixel rim outline with zero blur.

uniform sampler2D sprite_tex : source_color, filter_nearest;
uniform float flare_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flare_color : source_color = vec4(1.0, 0.94, 0.72, 1.0);
uniform float flare_boost : hint_range(1.0, 4.0) = 2.15;
uniform float rim_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.56, 0.16, 1.0);

void vertex() {
	// Fixed-Y billboard matching Godot Sprite3D BILLBOARD_FIXED_Y
	vec3 scale_v = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	vec3 cam_right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 up_dir = vec3(0.0, 1.0, 0.0);
	vec3 forward_dir = normalize(cross(cam_right, up_dir));
	mat4 bb = mat4(
		vec4(cam_right * scale_v.x, 0.0),
		vec4(up_dir * scale_v.y, 0.0),
		vec4(forward_dir * scale_v.z, 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
}

void fragment() {
	vec4 tex = texture(sprite_tex, UV);
	if (tex.a < 0.45) {
		discard;
	}
	vec2 px = 1.0 / vec2(textureSize(sprite_tex, 0));
	float edge_a = 0.0;
	if (rim_intensity > 0.01) {
		float n1 = texture(sprite_tex, UV + vec2(px.x, 0.0)).a;
		float n2 = texture(sprite_tex, UV - vec2(px.x, 0.0)).a;
		float n3 = texture(sprite_tex, UV + vec2(0.0, px.y)).a;
		float n4 = texture(sprite_tex, UV - vec2(0.0, px.y)).a;
		float min_n = min(min(n1, n2), min(n3, n4));
		edge_a = 1.0 - step(0.45, min_n);
	}
	vec3 base_col = tex.rgb;
	vec3 rimmed = mix(base_col, rim_color.rgb * 1.65, edge_a * rim_intensity);
	vec3 final_col = mix(rimmed, flare_color.rgb * flare_boost, flare_mix);
	ALBEDO = final_col;
	ALPHA = 1.0;
}
