shader_type spatial;
render_mode unshaded, cull_back;

varying vec2 hall;

void vertex() {
	hall = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float grain(vec2 id) {
	vec3 p = fract(vec3(id.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	// Cut slate in courses concentric with the brass instrument track.
	vec2 plane = floor(hall * 31.0) / 31.0;
	vec2 ellipse = plane * vec2(1.0, 1.45);
	float radius = length(ellipse);
	float row = radius / 0.92;
	float arc = (atan(ellipse.y, ellipse.x) / TAU + 0.5) * floor(4.0 * floor(row) + 8.0);
	vec2 cut = vec2(arc + floor(row)*0.47, row);
	vec2 edge = min(fract(cut), 1.0 - fract(cut));
	float seam = min(edge.x * 1.6, edge.y);
	float stone = grain(floor(cut));
	float fleck = grain(plane * 31.0);
	float vein = grain(floor(plane * vec2(7.0, 12.0) + sin(plane.y * 6.0)));
	vec3 slate = mix(vec3(0.021,0.034,0.057), vec3(0.082,0.121,0.151), 0.7*stone+0.18*fleck+0.12*vein);
	slate *= mix(0.49,1.0,smoothstep(0.012,0.04,seam));
	slate += vec3(0.019) * (1.0-smoothstep(0.0,0.019,abs(seam-0.052))) * fleck;
	float lamp = length((abs(plane) - vec2(6.9,2.15)) * vec2(1.0,0.58));
	float blue = length(plane - vec2(5.0,0.9));
	vec3 light = vec3(0.13,0.065,0.015) * exp(-lamp*0.97);
	light += vec3(0.10,0.027,0.19) * exp(-blue*0.84);
	light += vec3(0.085,0.04,0.014) * exp(-abs(radius-10.7)*1.4);
	ALBEDO = (slate + light * (0.52+0.37*fleck)) * (1.0-0.38*smoothstep(1.7,6.9,plane.y));
}
