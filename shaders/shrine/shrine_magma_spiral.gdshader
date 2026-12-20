shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Smooth Luminous Golden-Amber Magma Spiral & Concentric Amphitheater Altar Shader
// Strictly preserves TEXTURE_FILTER_NEAREST pixel-art fidelity while animating flowing liquid magma.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D magma_mask_tex : filter_nearest, repeat_disable;
uniform float flow_speed = 0.55;
uniform float pulse_speed = 2.4;
uniform float emission_strength = 2.45;
uniform float heat_boost : hint_range(0.0, 2.0) = 0.0;
uniform vec3 magma_deep_col : source_color = vec3(0.88, 0.22, 0.05);
uniform vec3 magma_mid_col : source_color = vec3(1.0, 0.58, 0.12);
uniform vec3 magma_hot_col : source_color = vec3(1.0, 0.92, 0.56);

void fragment() {
	vec4 base = texture(albedo_tex, UV);
	if (base.a < 0.25) {
		discard;
	}
	vec4 mask = texture(magma_mask_tex, UV);
	float magma_amt = mask.r;
	float flow_coord = mask.g;
	float core_amt = mask.b;

	vec2 centered = UV - vec2(0.5);
	float dist = length(centered) * 2.0;
	float ang = atan(centered.y, centered.x);

	// Smooth polar heat wave flowing outward along the golden spiral & radial spillways!
	float wave1 = 0.5 + 0.5 * sin(flow_coord * 18.0 - TIME * flow_speed * 6.0 + ang * 2.0);
	float wave2 = 0.5 + 0.5 * sin(dist * 24.0 - TIME * flow_speed * 4.2 - ang * 3.0);
	float pulse = 0.88 + 0.12 * sin(TIME * pulse_speed);
	float dynamic_heat = clamp(core_amt * 0.72 + wave1 * 0.22 + wave2 * 0.16, 0.0, 1.0);

	vec3 glow_col = mix(magma_deep_col, magma_mid_col, smoothstep(0.05, 0.52, dynamic_heat));
	glow_col = mix(glow_col, magma_hot_col, smoothstep(0.50, 0.96, dynamic_heat));

	ALBEDO = mix(base.rgb, glow_col, magma_amt * 0.42);
	ROUGHNESS = mix(0.84, 0.22, magma_amt);
	METALLIC = mix(0.12, 0.02, magma_amt);
	EMISSION = glow_col * magma_amt * (emission_strength * pulse + heat_boost * 1.45);
}
