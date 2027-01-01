shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/epoch_surface.gdshaderinc"
varying vec2 p;
uniform vec2 span;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec2 edge=min(UV,1.-UV)*span;
	float grain=drift(p*19.3);
	float growth=drift(p*1.86)*.62+drift(p*.65)*.38;
	float d=min(edge.x,edge.y)+.29*growth+.088*grain;
	if(d<.269)discard;
	vec3 loam=mix(vec3(.018,.043,.019),vec3(.089,.19,.037),growth*.67+grain*.33);
	ALBEDO=loam*(.49+.54*canopy(p,TIME))*(1.+.47*(1.-smoothstep(.23,.62,d)));
	ROUGHNESS=.91;
}
