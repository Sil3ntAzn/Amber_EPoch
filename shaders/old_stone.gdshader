shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 dye : source_color;
uniform int pattern;
uniform float size=1.;
uniform float age=1.;
uniform float verge=0.;
uniform bool along_z=false;
varying vec3 wp;
varying vec3 wn;

vec2 seed(vec2 v) {
	vec3 q=fract(v.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.xx+q.yz)*q.zy);
}
float noise_at(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(seed(i).x,seed(i+vec2(1.,0.)).x,f.x),
		mix(seed(i+vec2(0.,1.)).x,seed(i+vec2(1.,1.)).x,f.x),f.y);
}
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 a=abs(wn);
	vec2 uv=(a.y>.69 ? wp.xz : vec2(a.x>a.z ? wp.z:wp.x,wp.y))*size;
	float soft=noise_at(uv*2.8);
	float flaw=noise_at(uv*9.+vec2(soft*.62));
	float grain=noise_at(uv*43.);
	float fine=noise_at(uv*124.);
	vec2 p=uv+.039*(flaw-.5)+.015*(grain-.5)+.08*(soft-.5);
	float edge=1.;
	float rock=.5;
	float bevel=0.;
	if(pattern==0 || pattern==4) {
		p*=vec2(1.54,1.87);
		vec2 tile=floor(p);
		vec2 local=fract(p);
		float nearest=55.;
		float next=56.;
		for(int i=-1;i<=1;i++){
			for(int j=-1;j<=1;j++){
				vec2 cell=vec2(float(i),float(j));
				vec2 salt=seed(tile+cell);
				vec2 v=cell+.18+salt*.64-local;
				float d=dot(v,v);
				if(d<nearest){next=nearest;nearest=d;rock=salt.x;}
				else{next=min(next,d);}
			}
		}
		edge=(sqrt(next)-sqrt(nearest))*.52;
	} else if(pattern==1){
		vec2 b=p*vec2(1.56,3.75);
		b.x+=.5*mod(floor(b.y),2.);
		rock=seed(floor(b)).x;
		vec2 line=.5-abs(fract(b)-.5);
		edge=min(line.x*1.7,line.y);
	} else if(pattern==2){
		rock=noise_at(uv*vec2(2.,35.)+soft*.49);
	} else if(pattern==5){
		rock=noise_at(uv*vec2(22.,1.9)+flaw*.37);
	} else if(pattern==6){
		rock=noise_at(uv*vec2(3.,8.));
	}
	float chips=(.61+rock*.37+soft*.23+flaw*.29+grain*.27+fine*.18);
	chips*=.76;
	vec3 base=dye*chips;
	if(pattern==4)base*=.68+smoothstep(0.,.25,edge)*.34;
	if(pattern==6)base*=mix(vec3(.29,.40,.23),vec3(.86,1.,.65),flaw);
	if(pattern==5 || pattern==2)base*=.41+rock*.93;
	float raised=smoothstep(.007,.047,edge+grain*.02);
	float lit=(1.-smoothstep(.02,.10,edge))*raised;
	base*=.35+.65*raised;
	base+=dye*lit*.23;
	float moss=smoothstep(.65,.88,soft*.6+flaw*.26+grain*.14)*age;
	base=mix(base,base*vec3(.47,.78,.27),moss);
	// Round chipped bevels catch a narrow glancing light across the joints.
	if(pattern==0 || pattern==1 || pattern==4) {
		float slope=clamp((dFdx(raised)+dFdy(raised))*.33,-.23,.24);
		base*=.77+.27*flaw+.18*grain+slope;
	}
	float shade=noise_at(wp.xz*.41+vec2(TIME*.014,.0));
	float dapples=smoothstep(.48,.8,shade+flaw*.12);
	base*=1.-.35*dapples;
	base*=.78+.36*noise_at(wp.xz*1.5+shade);
	if(verge>0.) {
		float dist=verge-abs(along_z?wp.x:wp.z);
		float break_up=dist-.13*soft-.082*flaw-.048*grain;
		if(break_up<-.052)discard;
		base=mix(base*vec3(.36,.73,.18),base,smoothstep(-.05,.11,break_up));
	}
	ALBEDO=base;
	ROUGHNESS=.91;
}
