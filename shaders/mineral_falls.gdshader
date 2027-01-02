shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
#include "res://shaders/epoch_surface.gdshaderinc"
uniform vec3 tint : source_color;
uniform bool molten;
uniform float phase;
void fragment(){
	vec2 p=vec2(UV.x,UV.y-TIME*(molten?.16:.44)+phase);
	float v=drift(p*vec2(8.,2.));
	float run=drift(p*vec2(44.,4.)+.39*v);
	float ribs=drift(p*vec2(115.,6.)+.45*v);
	float edge=min(UV.x,1.-UV.x);
	if(edge<.023+.085*run)discard;
	float frost=smoothstep(.79,1.,UV.y+.093*v);
	float foam=.12+.3*run+.36*v+.27*ribs;
	if(molten){
		ALBEDO=tint*.19;
		EMISSION=mix(tint*.35,vec3(1.,.53,.08),smoothstep(.3,.96,foam))*foam*1.77;
	}else{
		ALBEDO=mix(tint*.4,vec3(.66,.88,.91),foam*foam+.34*frost);
		EMISSION=tint*.28*foam;
	}
	ROUGHNESS=.28;
}
