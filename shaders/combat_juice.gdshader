shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.10, 0.10, 0.14, 1.0);
uniform bool enable_outline = true;

uniform vec4 flash_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

uniform vec4 rage_color : source_color = vec4(0.95, 0.35, 0.12, 1.0);
uniform float rage_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float rage_pulse_speed = 6.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;

	// 4-neighbor pixel outline check
	float neighbor_alpha = 0.0;
	if (enable_outline) {
		neighbor_alpha = max(neighbor_alpha, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
		neighbor_alpha = max(neighbor_alpha, texture(TEXTURE, UV + vec2(-px.x, 0.0)).a);
		neighbor_alpha = max(neighbor_alpha, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
		neighbor_alpha = max(neighbor_alpha, texture(TEXTURE, UV + vec2(0.0, -px.y)).a);
	}

	float is_outline = step(0.1, neighbor_alpha) * (1.0 - step(0.1, tex.a));
	float pulse = 0.5 + 0.5 * sin(TIME * rage_pulse_speed);
	vec4 active_outline = mix(outline_color, rage_color, rage_intensity * (0.6 + 0.4 * pulse));

	// Apply subtle inner rage tint + solid hit flash on opaque pixels
	vec3 body_rgb = mix(tex.rgb, rage_color.rgb, rage_intensity * 0.22 * pulse);
	body_rgb = mix(body_rgb, flash_color.rgb, flash_amount);

	vec4 final_color = mix(vec4(body_rgb, tex.a), active_outline, is_outline);
	COLOR = final_color;
}
