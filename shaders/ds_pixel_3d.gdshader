shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_back;

// BW2-style crisp nearest-neighbor pixel-art 3D surface shader with Era lighting tint
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 era_tint : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform float vertex_snap_grid : hint_range(0.0, 256.0) = 192.0;
uniform float fog_density : hint_range(0.0, 1.0) = 0.0;
uniform vec3 fog_color : source_color = vec3(0.36, 0.72, 0.78);

void vertex() {
	if (vertex_snap_grid > 0.0) {
		vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		clip.xy = floor(clip.xy / clip.w * vertex_snap_grid) / vertex_snap_grid * clip.w;
		POSITION = clip;
	}
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.45) {
		discard;
	}
	ALBEDO = tex.rgb * era_tint.rgb;
}
