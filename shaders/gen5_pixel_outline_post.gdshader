shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 target_resolution = vec2(480.0, 270.0); // Legacy/optional coarse snap target
uniform float outline_threshold : hint_range(0.05, 0.5) = 0.16;
uniform float outline_strength : hint_range(0.0, 1.0) = 0.45;
uniform bool preserve_native_hd2d_clarity = true;

void fragment() {
	if (preserve_native_hd2d_clarity) {
		// Preserve razor-sharp native HD-2D pixel density for 80x80 NPCs, character faces & signs!
		// Uses native SCREEN_PIXEL_SIZE with a high threshold so only bold 3D silhouettes receive
		// a subtle 1px ink accent without ever smudging character eyes or pixel-art sprites.
		vec4 col = texture(screen_texture, SCREEN_UV);
		vec2 step_uv = SCREEN_PIXEL_SIZE;
		float l_c = dot(col.rgb, vec3(0.299, 0.587, 0.114));
		float l_r = dot(texture(screen_texture, SCREEN_UV + vec2(step_uv.x, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
		float l_d = dot(texture(screen_texture, SCREEN_UV + vec2(0.0, step_uv.y)).rgb, vec3(0.299, 0.587, 0.114));
		float edge = max(abs(l_c - l_r), abs(l_c - l_d));
		float hi_thresh = max(outline_threshold, 0.32);
		if (edge > hi_thresh) {
			col.rgb *= (1.0 - outline_strength * 0.14);
		}
		COLOR = col;
	} else {
		vec2 pixel_uv = (floor(SCREEN_UV * target_resolution) + 0.5) / target_resolution;
		vec2 step_uv = 1.0 / target_resolution;

		vec4 col = texture(screen_texture, pixel_uv);

		// Lightweight edge detection for crisp dark pixel outlines on 3D props
		float l_c = dot(col.rgb, vec3(0.299, 0.587, 0.114));
		float l_r = dot(texture(screen_texture, pixel_uv + vec2(step_uv.x, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
		float l_d = dot(texture(screen_texture, pixel_uv + vec2(0.0, step_uv.y)).rgb, vec3(0.299, 0.587, 0.114));

		float edge = max(abs(l_c - l_r), abs(l_c - l_d));
		if (edge > outline_threshold) {
			col.rgb *= (1.0 - outline_strength);
		}

		COLOR = col;
	}
}
