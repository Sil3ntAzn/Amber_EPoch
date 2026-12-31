shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Sample a continuous pixel grid across merged road meshes. Each cell of
// the map is a metre, independent of how long a horizontal mesh run is.
uniform vec3 stone : source_color;
uniform vec3 inlay : source_color;
uniform int district = 0; // dressed stone, worn trail, relay district, alpine
uniform float wetness = 0.0;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash_at(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

// Three-toed impressions recur in pairs beside the old herd trail.
float track(vec2 p) {
	p.x = abs(p.x);
	float toe = step(abs(p.x + p.y - 1.0), 0.1) * step(p.x, 3.0);
	float heel = step(p.x, 1.0) * step(abs(p.y - 1.0), 1.0);
	float claw = step(p.x, 0.1) * step(abs(p.y + 2.0), 1.0);
	return max(max(toe, heel), claw);
}

void fragment() {
	vec2 px = floor(ground * 16.0);
	bool urban = district == 2;
	bool trail = district == 1;
	vec2 size = urban ? vec2(20., 16.) : vec2(15., 9.);
	float row = floor(px.y / size.y);
	vec2 grid = px + vec2(floor(hash_at(vec2(row, 3.)) * size.x), 0.);
	vec2 slab = floor(grid / size);
	vec2 uv = mod(grid, size);
	vec2 edge = min(uv, size - 1.0 - uv);
	float seed = hash_at(slab);
	float grain = hash_at(px);
	float stain = hash_at(floor((px + seed * 8.0) / vec2(4., 3.)));
	float chip = (trail ? 3.0 : 1.0) * step(0.72, grain);
	float bevel = min(edge.x, edge.y);
	float joint = max(1.0 - step(0.5, min(uv.x, uv.y)), 1.0 - step(1.0 + chip, edge.x + edge.y));
	float tone = 0.80 + seed * 0.25 + (grain - 0.5) * 0.065 + (stain - 0.5) * 0.08;
	tone += step(min(uv.x, uv.y), 1.1) * 0.14 - step(bevel, 0.1) * 0.10;
	vec3 rock = stone * tone;
	vec3 grout = stone * (0.46 + stain * 0.15);
	if (trail) {
		float dust = smoothstep(0.38, 0.66, stain * 0.32 + seed * 0.5 + grain * 0.18);
		rock = mix(rock, stone * (0.75 + grain * 0.2), dust);
		joint *= 1.0 - dust;
		grout = mix(grout, vec3(0.12, 0.17, 0.07), step(0.6, stain));
	}
	if (district == 3) {
		float frost = step(0.84, 0.45 * stain + 0.35 * grain + 0.30 * joint);
		rock = mix(rock, vec3(0.8, 0.88, 0.95), frost);
		grout = mix(grout, rock, frost);
	}
	vec3 col = mix(rock, grout, joint);
	if (urban) {
		// Patinated brass channels, occasional turquoise glass terminals.
		vec2 panel = mod(px, vec2(64., 48.));
		float line = step(abs(panel.x - 5.), 0.1) + step(abs(panel.y - 8.), 0.1);
		float node = max(abs(panel.x - 5.), abs(panel.y - 8.));
		col = mix(col, vec3(0.32, 0.20, 0.10), min(line, 1.) * .7);
		if (node < 3.) {
			col = node < 2. ? inlay : vec3(0.15, 0.12, 0.08);
			EMISSION = inlay * step(node, 1.1) * 0.32;
		}
	} else {
		vec2 tile = mod(px, vec2(56., 64.));
		float mark = max(track(tile - vec2(22., 37.)), track(tile - vec2(29., 26.)));
		float chance = hash_at(floor(px / vec2(56., 64.)));
		col = mix(col, col * .36 + inlay * .12, mark * step(chance, trail ? .87 : .24));
	}
	ALBEDO = col;
	ROUGHNESS = mix(.91, .36, wetness);
	METALLIC = mix(.035, .17, wetness);
}
