shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Sample a continuous pixel grid across merged road meshes. Each cell of
// the map is a metre, independent of how long a horizontal mesh run is.
uniform vec3 stone : source_color;
uniform vec3 inlay : source_color;
uniform int district = 0; // dressed stone, worn trail, relay district, alpine
uniform float salt = 0.;
uniform float wetness = 0.0;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

// Three-toed impressions recur in pairs beside the old herd trail.
float track(vec2 p) {
	p.x = abs(p.x);
	float toe = step(abs(p.x + p.y - 1.0), 0.1) * step(p.x, 3.0);
	float heel = step(p.x, 1.0) * step(abs(p.y - 1.0), 1.0);
	float claw = step(p.x, 0.1) * step(abs(p.y + 2.0), 1.0);
	return max(max(toe, heel), claw);
}

// Coverage is sampled at the same cell centres used by navigation.
// Round out joins and expose a broken shoulder even on one-cell paths.
uniform sampler2D footprint : filter_linear, repeat_disable, hint_default_white;
uniform vec3 verge : source_color;
#include "res://shaders/epoch_surface.gdshaderinc"

float coverage(vec2 uv) {
	vec2 d=vec2(.54)/vec2(textureSize(footprint,0));
	return texture(footprint,uv).r*.44+.14*(
		texture(footprint,uv+d).r+texture(footprint,uv-d).r+
		texture(footprint,uv+vec2(d.x,-d.y)).r+texture(footprint,uv+vec2(-d.x,d.y)).r);
}

void fragment(){
	float mask=coverage(UV);
	if(mask<.09){discard;}
	vec2 p=ground;
	bool urban=district==2;
	bool trail=district==1;
	float grit=drift(p*23.);
	float dust=drift(p*5.7);
	float stain=drift(p*1.53);
	float bend=drift(p*.63);
	float wear=(bend-.5)*.29+(stain-.5)*.18+(dust-.5)*.14+(grit-.5)*.15;
	float edge=mask-.416+wear*(urban?.42:1.);
	if(edge<-.094){discard;}
	float shoulder=1.-smoothstep(.0,.21,edge);
	vec2 wobble=vec2(stain,drift(p*1.9+21.))-.5;
	vec2 q=(p+.127*wobble+.038*dust)*vec2(1.44+.23*sin(salt),1.96+.26*cos(salt))+salt;
	vec4 stonework=fieldstone(q);
	if(urban){
		// Interlocking panels with clipped corners and recessed brass conduits.
		vec2 plate=p*vec2(.94,1.33);
		plate.x+=mod(floor(plate.y),2.)*.5;
		vec2 k=abs(fract(plate)-.5);
		float bevel=min(.5-max(k.x,k.y),(.92-k.x-k.y)*.707);
		stonework=vec4(bevel,seed_at(floor(plate)),sign(.5-fract(plate)));
	}
	float seam=stonework.x+.027*(grit-.5);
	float width=max(.007,min(.03,fwidth(seam)*.47));
	float face=smoothstep(.014-width,.019+width,seam);
	float lip=face*(1.-smoothstep(.021,.068,seam));
	float light=dot(stonework.zw,vec2(.6,.8));
	float variation=.42+.43*stonework.y+.26*stain+.26*grit+.18*dust;
	float lichen=smoothstep(.61,.81,.53*bend+.24*grit+.36*dust);
	variation*=.91+.15*drift(p*.42+salt);
	vec3 rock=stone*(variation+lip*(.11+.32*light));
	vec3 mortar=verge*(.52+.48*grit);
	vec3 col=mix(mortar,rock,face);
	float soil=clamp(.66+grit*.36+dust*.21+stain*.16,.35,1.3);
	if(!urban && district!=3){
		col=mix(col,col*vec3(.48,.82,.31),lichen*(.64*shoulder+.31*(1.-face)+.12));
	}
	float worn=shoulder*.58;
	if(trail) worn=max(worn,smoothstep(.11,.68,bend*.64+dust*.29+stain*.31));
	col=mix(col,stone*soil*vec3(1.,.93,.78),worn);
	col=mix(col,verge*soil,smoothstep(.55,1.,shoulder)*.84);
	if(district==3) col=mix(col,vec3(.65,.76,.85),smoothstep(.66,.92,bend*.42+stain*.33+grit*.21+shoulder*.26));
	vec2 px=floor(p*16.);
	if(urban){
		vec2 line=abs(mod(p,vec2(5.32,4.52))-vec2(1.61,.92));
		float panel=min(line.x,line.y);
		float node=length(line);
		float join=1.-smoothstep(.029,.046,panel);
		float power=pow(.5+.5*cos((p.x+p.y)*2.7-TIME*1.6),8.);
		EMISSION=inlay*(1.-smoothstep(.004,.018,panel))*(.14+.62*power);
		col=mix(col,vec3(.36,.23,.116),max(join,1.-smoothstep(.103,.12,node))*.75);
		if(node<.084){
			col=inlay;
			EMISSION=inlay*.52;
		}
	} else {
		vec2 tile=mod(px,vec2(56.,64.));
		float mark=max(track(tile-vec2(22.,37.)),track(tile-vec2(29.,26.)));
		col=mix(col,col*.36+inlay*.12,mark*step(seed_at(floor(px/vec2(56.,64.))),trail?.72:.13));
	}
	float sun=canopy(p,TIME);
	ALBEDO=col*mix(vec3(.44,.54,.63),vec3(1.08,1.03,.91),sun);
	ROUGHNESS=mix(.91,.4,wetness);
	SPECULAR=.2+.28*wetness;
}
