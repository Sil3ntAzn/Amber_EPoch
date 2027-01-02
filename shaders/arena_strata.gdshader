shader_type spatial;
render_mode diffuse_lambert, cull_disabled, depth_draw_never;
#include "res://shaders/epoch_surface.gdshaderinc"
uniform sampler2D original : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color;
uniform int climate;
uniform vec2 radius;
varying vec2 p;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec4 art=texture(original,UV)*tint;
	vec2 q=p/radius;
	float cloud=drift(p*.39);
	float grain=drift(p*12.6);
	float loam=drift(p*2.3+grain*.31);
	float grit=drift(p*28.);
	float edge=length(q)+.063*(loam-.5)+.044*(grain-.5);
	float bank=smoothstep(.52,.91,edge);
	float beam=canopy(p*.68,TIME);
	vec3 paint=art.rgb*(.59+.28*grain+.19*loam+.21*grit+.12*cloud);
	// Keep the centre quiet for telegraphs. Stronger relief and colour
	// changes belong at the edges and inherit the local lighting.
	if(climate==1 || climate==2){
		float leaf=smoothstep(.56,.91,edge+loam*.28+cloud*.17);
		vec3 grass=mix(vec3(.057,.093,.018),vec3(.235,.337,.083),grit*.36+loam*.39+grain*.24);
		if(climate==2)grass*=vec3(.48,.79,.81);
		paint=mix(paint,grass,leaf*.83);
		paint*=mix(vec3(.54,.63,.68),vec3(1.06,1.,.87),beam);
	}else if(climate==3){
		float tide=edge+sin(TIME*1.4+q.x*9.+loam)*.048;
		paint*=mix(vec3(.93,.92,.87),vec3(.37,.57,.68),smoothstep(.35,.9,tide));
		paint+=vec3(.15,.24,.24)*(1.-smoothstep(.0,.035,abs(tide-.79)))*grain;
	}else if(climate==4){
		paint*=mix(vec3(.78,.66,.72),vec3(1.14,.91,.72),cloud);
	}else{
		paint*=.59+.37*beam;
	}
	ALBEDO=paint;
	ALPHA=art.a;
	ROUGHNESS=.86-.16*bank;
}
