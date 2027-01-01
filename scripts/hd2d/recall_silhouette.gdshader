shader_type canvas_item;
render_mode unshaded;
uniform bool release = false;
uniform float charge : hint_range(0.0, 1.0);

void fragment() {
	vec4 frame = texture(TEXTURE, UV);
	vec3 hot = mix(vec3(1.0, 0.08, 0.15), vec3(1.0, 0.96, 0.91), charge * charge);
	if (release) {
		hot = mix(vec3(0.35, 0.86, 1.0), vec3(1.0), charge);
	}
	COLOR = vec4(mix(frame.rgb, hot, charge), frame.a * (release ? charge : 1.0));
}
