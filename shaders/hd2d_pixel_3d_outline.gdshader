shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

// Subtle HD-2D 1-pixel dark-ink silhouette & architectural crease outline post-process
// designed for low-resolution SubViewport (480x300) 3D diorama rendering in Godot 4 Forward+.
#if defined(CURRENT_RENDERER)
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
#define AMBER_OUTLINE_NORMALS 1
#elif CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define AMBER_OUTLINE_GL_DEPTH 1
#endif
#else
// Godot 4.3 loads this shader only on Forward+.
#define AMBER_OUTLINE_NORMALS 1
#endif

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#if defined(AMBER_OUTLINE_NORMALS)
uniform sampler2D normal_rough_tex : hint_normal_roughness_texture, filter_nearest;
#endif

uniform vec3 outline_color : source_color = vec3(0.05, 0.04, 0.08);
uniform float outline_strength : hint_range(0.0, 1.0) = 0.55;
uniform float depth_threshold : hint_range(0.01, 0.30) = 0.055;
uniform float normal_threshold : hint_range(0.10, 1.20) = 0.48;
uniform float max_outline_dist : hint_range(4.0, 40.0) = 19.5;

void vertex() {
	// Z = 0.5 sits strictly inside [0, 1] clip space across both reverse-Z and standard-Z backends.
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float raw_d = texture(depth_tex, uv).r;
	if (raw_d <= 0.00001) {
		return 1000.0;
	}
#if defined(AMBER_OUTLINE_GL_DEPTH)
	vec3 ndc = vec3(uv, raw_d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_d);
#endif
	vec4 view = inv_proj * vec4(ndc, 1.0);
	if (abs(view.w) < 0.00001) {
		return 1000.0;
	}
	return -view.z / view.w;
}

#if defined(AMBER_OUTLINE_NORMALS)
vec3 unpack_normal(vec2 uv) {
	vec3 enc = texture(normal_rough_tex, uv).rgb * 2.0 - 1.0;
	float len2 = dot(enc, enc);
	if (len2 < 0.0001) {
		return vec3(0.0, 0.0, 1.0);
	}
	return enc * inversesqrt(len2);
}
#endif

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 base_col = texture(screen_tex, uv).rgb;

	float dc = linear_depth(uv, INV_PROJECTION_MATRIX);
	if (dc > max_outline_dist) {
		ALBEDO = base_col;
	} else {
		float dl = linear_depth(uv + vec2(-px.x, 0.0), INV_PROJECTION_MATRIX);
		float dr = linear_depth(uv + vec2( px.x, 0.0), INV_PROJECTION_MATRIX);
		float du = linear_depth(uv + vec2(0.0, -px.y), INV_PROJECTION_MATRIX);
		float dd = linear_depth(uv + vec2(0.0,  px.y), INV_PROJECTION_MATRIX);

		// Draw 1px silhouette outline on foreground 3D props facing farther backdrop
		float inv_d = 1.0 / max(dc, 0.85);
		float d_edge = max(
			max(dl - dc, dr - dc),
			max(du - dc, dd - dc)
		) * inv_d;
		float depth_mask = smoothstep(depth_threshold, depth_threshold * 1.75, d_edge);

		float edge_mask = depth_mask;
#if defined(AMBER_OUTLINE_NORMALS)
		// Add interior creases where the renderer provides a normal buffer.
		vec3 nc = unpack_normal(uv);
		float nl = 1.0 - max(dot(nc, unpack_normal(uv + vec2(-px.x, 0.0))), 0.0);
		float nr = 1.0 - max(dot(nc, unpack_normal(uv + vec2( px.x, 0.0))), 0.0);
		float nu = 1.0 - max(dot(nc, unpack_normal(uv + vec2(0.0, -px.y))), 0.0);
		float nd = 1.0 - max(dot(nc, unpack_normal(uv + vec2(0.0,  px.y))), 0.0);
		float n_edge = max(max(nl, nr), max(nu, nd));
		float normal_mask = smoothstep(normal_threshold, normal_threshold + 0.25, n_edge) * 0.46;
		edge_mask = max(edge_mask, normal_mask);
#endif

		// Protect luminous emissive crystal ridges, fire cores & shiny sparkles from blackening
		float luma = dot(base_col, vec3(0.299, 0.587, 0.114));
		float bright_guard = 1.0 - smoothstep(0.85, 1.35, luma);

		// Distance attenuation so distant cavern walls stay clean
		float dist_fade = 1.0 - smoothstep(max_outline_dist * 0.60, max_outline_dist, dc);

		float edge = clamp(edge_mask, 0.0, 1.0) * outline_strength * bright_guard * dist_fade;
		ALBEDO = mix(base_col, outline_color, edge);
	}
}
