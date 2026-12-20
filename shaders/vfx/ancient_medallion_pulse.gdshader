shader_type canvas_item;

// Pulsing Molten-Amber Emission Shader for The Ancient Spark Medallion
// Strictly preserves TEXTURE_FILTER_NEAREST pixel crispness while sweeping warm molten energy
// radially from the white-hot spiral core through the ammonite chambers and 4 cardinal gems!

uniform float time_sec = 0.0;
uniform float reveal_progress : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}

	vec2 d = UV - vec2(0.5, 0.5);
	float dist = length(d) * 2.0; // 0 at center -> 1 at outer rim
	float ang = atan(d.y, d.x);

	// Detect warm molten-amber spiral & cardinal gem pixels vs cool dark basalt/bronze stone
	float warmth = max(0.0, tex.r - tex.b * 0.95);
	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float is_molten = smoothstep(0.28, 0.58, warmth) * smoothstep(0.32, 0.65, luma);

	// Outward molten pulse surging along the Fibonacci spiral + subtle shimmer on cardinal gems
	float spiral_wave = 0.5 + 0.5 * sin(dist * 11.0 - ang * 1.0 - time_sec * 4.4);
	float gem_ring = smoothstep(0.68, 0.78, dist) * smoothstep(0.94, 0.84, dist);
	float gem_glint = 0.5 + 0.5 * sin(time_sec * 3.8 + ang * 2.0);
	float core_breathe = (0.5 + 0.5 * sin(time_sec * 3.0)) * smoothstep(0.62, 0.0, dist);

	// Subtle metallic specular sheen sweeping across the carved aged-bronze bezel
	float sheen_band = exp(-pow((d.x * 0.72 + d.y * 0.68) - sin(time_sec * 0.95) * 0.45, 2.0) * 32.0);
	float is_bronze_rim = smoothstep(0.58, 0.66, dist) * (1.0 - is_molten) * smoothstep(0.22, 0.46, luma);

	vec3 col = tex.rgb;
	col += vec3(0.26, 0.16, 0.04) * is_molten * (spiral_wave * 0.65 + core_breathe * 0.55);
	col += vec3(0.30, 0.22, 0.08) * is_molten * gem_ring * gem_glint;
	col += vec3(0.20, 0.16, 0.08) * is_bronze_rim * sheen_band;

	// Crisp reveal alpha fade-in
	float vis = clamp(reveal_progress * 2.4 + 0.18, 0.0, 1.0);
	COLOR = vec4(col, tex.a * vis);
}
