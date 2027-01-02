shader_type spatial;
render_mode diffuse_lambert;
#include "res://shaders/epoch_surface.gdshaderinc"
// The inductor at the heart of Galvona. Spiral copper traces in cast
// basalt, with a moving charge between the twelve ceramic insulators.
void fragment(){
	vec2 p=(UV-.5)*2.;
	float r=length(p);
	if(r>.997) discard;
	float a=atan(p.y,p.x+.00001)/TAU+.5;
	float flake=drift(p*78.);
	float stain=drift(p*7.);
	float wear=.56+.48*flake+.21*stain;
	vec3 alloy=vec3(.56,.235,.061)*wear;
	vec3 rock=vec3(.047,.084,.11)*wear;
	float spokes=abs(fract(12.*a)-.5);
	float arm=abs(fract(a*3.+r*3.1)-.5);
	float ring=min(abs(r-.943),min(abs(r-.68),abs(r-.235)));
	vec3 col=mix(rock,alloy,1.-smoothstep(.021,.033,ring));
	if(r>.743 && r<.891){
		col=mix(rock,vec3(.17,.244,.27)*wear,step(.04,spokes));
		if(spokes>.16 && spokes<.34 && abs(r-.82)<.029) col=alloy;
	}
	if(r>.29 && r<.62){
		col=mix(col,alloy,1.-smoothstep(.115,.16,arm));
	}
	float lamp=length(vec2(spokes*.49,r-.821));
	float arc=(1.-smoothstep(.032,.055,arm))*step(.30,r)*step(r,.61);
	float pulse=.5+.5*cos(3.*TAU*a-TIME*1.92);
	float socket=1.-smoothstep(.024,.041,lamp);
	EMISSION=vec3(.03,1.,.98)*(.43+1.21*pulse)*(socket+.47*arc);
	ALBEDO=col*(.6+.41*smoothstep(.0,.039,.997-r));
	ROUGHNESS=.53+.2*stain;
	METALLIC=.24;
}
