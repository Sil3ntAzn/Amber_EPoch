shader_type spatial;
render_mode diffuse_lambert;
#include "res://shaders/epoch_surface.gdshaderinc"
uniform sampler2D bed : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color;
uniform vec3 tracer : source_color;
uniform int kind;
varying vec2 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
	float patch=drift(p*.42);
	float fleck=drift(p*16.);
	float rock=drift(p*2.25);
	vec3 base=texture(bed,p*.39).rgb*tint;
	float rim=smoothstep(.36,.91,length(p/vec2(17.1,9.7)));
	float glint=.5+.5*sin(.71*p.x+.41*p.y+TIME*1.6);
	if(kind==1 || kind==2){
		vec2 plate=p*vec2(.49,.76);
		plate.x+=.5*mod(floor(plate.y),2.);
		vec2 local=abs(fract(plate)-.5);
		float edge=min(.5-max(local.x,local.y),.91-local.x-local.y);
		float chip=seed_at(floor(plate));
		base=mix(base,vec3(.17,.22,.28)*tint,.47);
		base*=.64+.34*chip+.26*smoothstep(.016,.047,edge);
		float conductor=abs(length(p/vec2(15.4,8.5))-.94);
		float joint=1.-smoothstep(.004,.015,conductor);
		EMISSION=tracer*(.25+.32*glint)*joint;
		ROUGHNESS=.49+.24*rock;
	}else if(kind==3){
		vec4 block=fieldstone(p*.64+.14*rock);
		float fissure=1.-smoothstep(.004,.031,block.x+.024*(fleck-.56));
		EMISSION=tracer*fissure*(.13+.66*rim)*(.44+.57*glint)*rock;
		base*=.62+.54*block.y;
		ROUGHNESS=.85;
	}else{
		base*=mix(vec3(.58,.61,.65),vec3(1.05,1.,.93),canopy(p*.63,TIME));
		ROUGHNESS=.85;
	}
	ALBEDO=base*(.58+.24*patch+.24*fleck+.18*rock);
}
