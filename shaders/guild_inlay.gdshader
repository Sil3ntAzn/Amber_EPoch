shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform vec3 pigment : source_color;
uniform int carving;
uniform int rays;
float thread(float v,float r){return 1.-smoothstep(r,r+.012,abs(v));}
void fragment(){
	vec2 p=UV*2.-1.;
	float radius=length(p);
	float a=atan(p.y,p.x+.00001);
	float count=float(rays);
	vec2 v=abs(p);
	float edge=radius;
	float signet=0.;
	if(carving==0){
		// Wound ammonite and nacre chambers.
		float t=fract(radius*3.5-a/6.283);
		signet=max(thread(t-.5,.054),.39*thread(sin(a*10.),.071));
	}else if(carving==1){
		edge=max(v.x,max(v.x*.5+v.y*.866,v.y));
		signet=min(1.,thread(fract(edge*3.3)-.5,.045)+thread(sin(a*count),.033));
	}else if(carving==2){
		edge=radius+.08*cos(count*a);
		signet=max(thread(radius-.38-.21*cos(a*count),.039),thread(radius-.29,.034));
	}else{
		edge=max(max(v.x,v.y),.72*(v.x+v.y));
		signet=max(thread(radius-.49,.036),thread(abs(v.x-v.y),.032)*smoothstep(.16,.45,radius));
		signet=max(signet,thread(v.x+v.y-.47,.032));
	}
	if(edge>.97)discard;
	float gold=max(thread(edge-.9,.027),thread(edge-.81,.008));
	gold=max(gold,signet*(1.-smoothstep(.7,.76,edge)));
	float weft=.97+.047*sin(UV.x*435.)+.057*sin(UV.y*462.);
	ALBEDO=mix(pigment*.7,vec3(.92,.64,.27),gold)*weft;
	ROUGHNESS=.81;
}
