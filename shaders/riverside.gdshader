shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/epoch_surface.gdshaderinc"
uniform float wind=.043;
varying vec3 pos;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// A single front passes through an entire patch. The second, shorter
	// wave keeps neighbouring fronds out of step. Roots stay planted.
	float gust=.64+.36*sin(pos.z*.52+pos.x*.71-TIME*1.38);
	float phase=pos.z*1.72+pos.x*.71-TIME*2.26;
	float tip=wind*UV.y*gust;
	VERTEX.x+=tip*(sin(phase)+.42*sin(phase*1.9+pos.x*3.6));
	VERTEX.z+=tip*.52*cos(phase*.87);
}
void fragment(){
	float sun=canopy(pos.xz,TIME);
	float patch=drift(pos.xz*2.05);
	float root=mix(.29,1.27,UV.y)*(.72+.4*patch);
	ALBEDO=COLOR.rgb*root*mix(vec3(.49,.64,.72),vec3(1.13,1.05,.81),sun);
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(.13,1.,.07));
	ROUGHNESS=.91;
}
