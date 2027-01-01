shader_type spatial;
render_mode diffuse_lambert;
#include "res://shaders/epoch_surface.gdshaderinc"

uniform vec3 timber : source_color;
varying vec3 p;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 v=p.xz;
	// Board lengths are independent of mesh rows. No UV restart at a join.
	float row=floor(v.y*3.);
	float phase=seed_at(vec2(row,16.));
	vec2 uv=vec2((v.x+phase*5.)*.31,v.y*3.);
	vec2 ends=min(fract(uv),1.-fract(uv));
	float cut=min(ends.x*3.22,ends.y*.333);
	float tone=seed_at(floor(uv));
	float knot=drift(v*vec2(2.7,6.2));
	vec2 w=vec2(v.x,v.y+.031*knot+.013*sin(v.x*3.3+row));
	float grain=drift(w*vec2(1.34,58.));
	float thread=drift(w*vec2(4.3,121.));
	vec3 wood=mix(timber,vec3(.154,.14,.115),.33*drift(v*.68));
	wood*=.18+.38*tone+.27*grain+.17*thread+.11*knot;
	wood*=.34+.66*smoothstep(.002,.015,cut);
	wood*=1.+.37*(1.-smoothstep(.008,.032,cut))*step(fract(uv.y),.5);
	float nail=length(vec2(ends.x*3.22-.085,ends.y*.333-.064));
	wood=mix(wood,vec3(.036,.026,.019)+vec3(.19)*step(nail,.012),1.-smoothstep(.016,.026,nail));
	ALBEDO=wood*(.42+.31*canopy(v,TIME));
	ROUGHNESS=.78;
}
