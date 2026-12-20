shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Subtle HD-2D breeze sway shader for cloth awnings, hanging cottage signs & window flowerboxes.
// Preserves crisp TEXTURE_FILTER_NEAREST pixel edges with alpha scissor and full directional shading.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float sway_amplitude : hint_range(0.0, 0.15) = 0.032;
uniform float sway_speed : hint_range(0.1, 6.0) = 1.9;
uniform float sway_phase = 0.0;
uniform bool anchor_top = false; // true = hanging signs/cloth swaying at bottom; false = plants/flowerboxes swaying at top

void vertex() {
	float weight = anchor_top ? UV.y : (1.0 - UV.y);
	float wave = sin(TIME * sway_speed + sway_phase + VERTEX.x * 2.4) * sway_amplitude * weight * weight;
	VERTEX.x += wave;
	VERTEX.z += wave * 0.35;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV) * tint_color;
	if (tex.a < 0.5) {
		discard;
	}
	ALBEDO = tex.rgb;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
}
