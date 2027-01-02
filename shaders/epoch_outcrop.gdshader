shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
#include "res://shaders/epoch_surface.gdshaderinc"
uniform vec3 mineral : source_color;
uniform vec3 veins : source_color;
uniform float district;
uniform float glow;
uniform float seed;
uniform bool strata = false;
uniform bool erode = false;
varying vec3 p;
varying vec3 n;
void vertex(){
	if(erode){
		vec2 v=VERTEX.xz;
		float angle=atan(v.y,v.x+.0001);
		float offset=.075*sin(3.*angle+seed)+.046*sin(7.*angle-seed)+.052*sin(5.*angle+seed*5.);
		VERTEX.xz*=1.+offset;
	}
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=abs(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 v=p.xz+seed;
	float patch=drift(v*.68);
	float grit=drift(v*24.);
	float vein=drift(v*3.3+patch);
	float shade=canopy(p.xz,TIME);
	vec4 f=fieldstone(v*vec2(1.05,1.38)+.18*vein+.048*grit);
	float crack=1.-smoothstep(.006,.032,f.x);
	float rim=1.-smoothstep(.024,.063,f.x);
	vec3 tint=mineral;
	if(strata||n.y<.47){
		vec2 cut=vec2(p.x+p.z*.72,p.y+.14*patch+.042*vein);
		float ledge=drift(cut*vec2(1.38,8.));
		float fracture=drift(cut*vec2(8.2,3.7));
		float band=fract(cut.y*3.27+.06*grit);
		float strata_light=.48+.47*ledge+.27*fracture+.15*grit-.35*smoothstep(.81,.98,band);
		tint=mix(mineral,veins,smoothstep(.6,1.,fracture)*.17)*strata_light;
		tint*=.49+.47*smoothstep(-.74,.24,p.y);
	}else if(district==1.){
		// Water-polished ice with a blue subsurface and fractures in the cap.
		tint=mix(mineral*.42,veins*.68+.32*mineral,patch)*(.76+.29*vein+.18*grit);
		tint+=vec3(.36,.59,.65)*(rim*.085+crack*.43)*(.25+vein);
	}else if(district==2.){
		tint=mix(mineral*.39,mineral*1.04,vein)*(.72+grit*.47+patch*.2);
		tint=mix(tint,vec3(.043,.087,.025),crack*.33);
	}else if(district==3.){
		vec2 plate=p.xz*vec2(.98,1.42);
		plate.x+=mod(floor(plate.y),2.)*.5;
		vec2 k=abs(fract(plate)-.5);
		float d=max(max(k.x,k.y),k.x+k.y-.405);
		tint*=.41+.28*seed_at(floor(plate))+.17*grit+.11*vein;
		tint*=1.-smoothstep(.47,.508,d)*.7;
		tint=mix(tint,veins,.41*(1.-smoothstep(.006,.014,abs(d-.435))));
	}else{
		tint*=.49+.31*f.y+.16*grit+.21*patch+.15*vein;
		tint*=1.+.18*rim-.68*crack;
		if(district==4.)tint=mix(tint,veins,crack*smoothstep(.19,.8,patch)*.7);
	}
	if(!strata){
		// Wind-polished edges and individual mineral inclusions on the cap.
		float grit_light=drift(v*vec2(8.7,12.1)+patch*.57);
		tint*=.72+.29*grit_light+.16*grit+.13*patch;
		if(district==3.){
			float pulse=pow(.5+.5*cos(dot(v,vec2(.43,.67))+TIME*1.7),6.);
			tint+=veins*.23*rim*pulse;
		}
		if(district==4.)tint+=veins*.31*crack*(.5+.5*sin(v.y*3.+TIME));
	}
	ALBEDO=tint*(.49+.53*shade);
	EMISSION=tint*glow;
	ROUGHNESS=district==1.?.43:.81;
	SPECULAR=.24;
}
