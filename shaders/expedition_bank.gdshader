shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bank : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 turf : source_color;
uniform vec3 track : source_color;
uniform vec3 loam : source_color;
uniform bool deck=false;
uniform bool garden=false;
uniform bool sand=false;
uniform bool flagstone=false;
#include "res://shaders/epoch_surface.gdshaderinc"
uniform bool relay = false;
varying vec3 pos;
void vertex(){pos=VERTEX;}
void fragment(){
	vec2 p=pos.xz;
	vec2 offset=.13*vec2(sin(1.21*p.y+.63*p.x),cos(1.3*p.x-.54*p.y))+.04*sin(p.yx*3.58);
	vec2 w=p+offset;
	vec3 grass=texture(meadow,w*.205).rgb;
	vec3 grain=texture(bank,w*1.17).rgb;
	float breakup=grain.r*.7+grain.g*.23+grain.b*.07;
	float mottled=.5+.31*sin(w.y*2.7+w.x*.71)+.19*cos(w.x*3.34+w.y);
	float clump=drift(p*2.6);
	float dirt=drift(p*8.+.6*clump);
	float flecks=drift(p*44.);
	float sun=canopy(p,TIME);
	vec3 a=grass*turf*(.46+.24*mottled+.45*clump+.51*flecks);
	a+=turf*vec3(.045,.093,.017)*clump*dirt;
	vec3 b=texture(road,(deck || flagstone ? p:w)*.475).rgb*track;
	vec3 dune=loam*(.64+.48*breakup+.13*mottled);
	if(garden){
		a=mix(a,dune,.05+.05*mottled);
		// Compress the centre into ochre earth, leave flint chips at its edge.
		vec4 stone=fieldstone(w*vec2(4.9,6.7)+.23*dirt);
		float chip=smoothstep(.12,.23,stone.x)*smoothstep(.56,.88,stone.y);
		b=mix(loam,track,.38+.25*clump)*(.34+.31*dirt+.45*flecks+.15*clump);
		b=mix(b,b*(.73+stone.y*.57+stone.z*.32),chip*smoothstep(.22,1.2,UV.x));
	}
	if(sand){a=dune;}
	float dist=UV.x;
	float tide=UV.y;
	float height=pos.y;
	float bank_mix=1.-smoothstep(-.5,-.1,height+.11*(breakup-.4));
	float wear=dist+.32*(dirt-.5)+.36*(clump-.5)+.25*(flecks-.5)+.08*sin(w.y*5.+w.x*3.);
	float path=1.-smoothstep(.68,1.31,wear);
	if(deck){
		// Worn bevel, a dark rim and broken grain along the boardwalk.
		float rim=dist+.035*(breakup-.45);
		float lip=smoothstep(.73,.76,rim)*(1.-smoothstep(.83,.85,rim));
		path=1.-smoothstep(.88,.94,rim);
		b*=.88+.21*mottled+.11*sin(p.x*12.+grain.r*12.+sin(p.y*.6));
		b=mix(b,vec3(.50,.285,.104)*(.55+.66*breakup),lip*.65);
		b*=1.-.37*smoothstep(.835,.88,rim);
		a*=1.-.38*(1.-smoothstep(.87,1.07,rim));
	}
	if(flagstone){path=1.-smoothstep(.76,.94,dist);}
	vec3 paint=mix(a,b,path);
	vec3 wet=texture(bank,vec2(w.x+w.y,height*1.9)*.46).rgb;
	vec3 beach=mix(dune,dune*.42+wet*.16,bank_mix);
	paint=mix(paint,beach,smoothstep(-.73,-.04,tide+.16*(breakup-.44))*(sand?.6:1.));
	paint=mix(paint,wet*vec3(.48,.4,.35),smoothstep(.29,.6,tide));
	paint*=1.-.32*smoothstep(-.35,-.08,tide);
	// Wet slate over the cut face, lichen on the shelf above the water.
	vec2 face_uv=vec2(p.x+p.y*.81,height*1.7+.09*clump);
	float erosion=drift(face_uv*vec2(4.,9.));
	vec3 rock=mix(vec3(.047,.041,.032),vec3(.34,.28,.19),erosion*flecks+.15*dirt);
	rock*=.53+.47*smoothstep(-.52,-.19,height);
	paint=mix(paint,rock,smoothstep(-.55,-.21,tide+.3*(dirt-.5)+.16*(flecks-.5)));
	ROUGHNESS=.92;
	if(relay){
		// Staggered basalt plates with a recessed copper raceway and a live glass core.
		vec2 cell=p*vec2(.84,1.38);
		cell.x+=.5*mod(floor(cell.y),2.);
		vec2 f=abs(fract(cell)-.5);
		float joint=min(.5-max(f.x,f.y),.91-f.x-f.y);
		float seam=smoothstep(.004,.028,joint);
		float rim=seam*(1.-smoothstep(.025,.06,joint));
		float metal=seed_at(floor(cell));
		vec3 slab=mix(vec3(.045,.083,.117),vec3(.19,.287,.315),metal*.39+path*.55);
		slab*=.67+.17*dirt+.24*flecks+.17*clump;
		slab*=.31+.69*seam+.48*rim;
		float line=abs(dist-1.26);
		slab=mix(slab,vec3(.45,.22,.065),1.-smoothstep(.062,.081,line));
		float wire=1.-smoothstep(.011,.031,line);
		float charge=.4+.6*pow(.5+.5*sin((p.x+p.y)*2.-TIME*2.),5.);
		EMISSION=vec3(.04,.69,.79)*wire*charge;
		paint=mix(slab,rock*.34,smoothstep(-.51,-.18,tide));
		ROUGHNESS=.44+.23*dirt;
	}
	ALBEDO=paint*mix(vec3(.46,.55,.63),vec3(1.12,1.04,.91),sun);
}
