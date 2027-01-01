shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/epoch_surface.gdshaderinc"
varying vec3 p;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 v=p.xz+vec2(p.y*.62,p.y*1.81);
	float grain=drift(v*41.)+.46*drift(v*13.);
	float layer=sin(p.y*79.+4.8*drift(v*3.4));
	ALBEDO=COLOR.rgb*(.71+.54*grain+.092*layer)*(.54+.54*smoothstep(.03,.145,p.y));
	ROUGHNESS=mix(.31,.88,smoothstep(.04,.14,p.y));
}
