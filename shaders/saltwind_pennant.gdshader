shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform vec3 dye : source_color = vec3(0.12,0.47,0.57);
uniform float wind_phase;
void vertex(){
	// UV.x is distance down the cloth. The hoist is stitched to the mast.
	float u = UV.x;
	float gust = TIME * 3.35 + wind_phase;
	float ripple = sin(gust - u * 5.) + .28 * sin(1.9 * gust - u * 8.);
	VERTEX.z += ripple * u * .09;
	VERTEX.y += u * (.035 * sin(.72*gust - u * 5.) - .046);
	VERTEX.y *= 1. - .82*u;
}
void fragment(){
	float piping = step(.435, abs(UV.y-.5));
	float band = 1.-smoothstep(.054,.064,abs(UV.x-.255));
	ALBEDO = mix(dye,vec3(.93,.57,.18),max(piping,band));
	ROUGHNESS = .91;
}
