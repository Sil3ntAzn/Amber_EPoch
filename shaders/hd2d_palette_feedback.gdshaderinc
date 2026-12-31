uniform vec3 sun_rim_color : source_color = vec3(1.0, 0.92, 0.72);
uniform float sun_rim_strength = 0.0;
uniform vec2 sun_rim_dir = vec2(0.7, -0.7);
uniform vec3 local_rim_color : source_color = vec3(1.0);
uniform float local_rim_strength = 0.0;
uniform vec2 local_rim_dir = vec2(0.0, 1.0);
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash_amount = 0.0;

vec3 palette_rim(vec2 uv) {
	vec2 texel = 1.0 / max(vec2(textureSize(albedo_tex, 0)), vec2(1.0));
	vec2 orientation = vec2(flip_x > 0.5 ? -1.0 : 1.0, 1.0);
	vec2 sun_uv = uv + round(normalize(sun_rim_dir + vec2(0.0001, 0.0))) * orientation * texel;
	vec2 local_uv = uv + round(normalize(local_rim_dir + vec2(0.0001, 0.0))) * orientation * texel;
	float sun_edge = 1.0 - smoothstep(0.2, 0.6, texture(albedo_tex, sun_uv).a);
	float local_edge = 1.0 - smoothstep(0.2, 0.6, texture(albedo_tex, local_uv).a);
	return 0.4 * (sun_rim_color * sun_edge * sun_rim_strength + local_rim_color * local_edge * local_rim_strength);
}
