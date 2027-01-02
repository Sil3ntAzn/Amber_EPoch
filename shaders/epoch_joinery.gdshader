shader_type spatial;
render_mode diffuse_lambert;
#include "res://shaders/epoch_surface.gdshaderinc"
uniform sampler2D original : source_color, repeat_enable, filter_linear;
uniform vec3 paint : source_color;
uniform vec2 tiles;
uniform vec2 span;
uniform vec3 accent : source_color;
uniform float motif;
uniform float light = 1.;
uniform float window = 0.;
uniform int workshop = 0;
uniform bool oak = false;
uniform bool wall = false;
uniform bool has_window = false;
varying vec3 p;
varying vec3 direction;
void vertex(){
	p=VERTEX;
	direction=NORMAL;
}
void fragment(){
	vec2 v=wall?vec2(abs(direction.x)>.5?p.z:p.x,-p.y):p.xz;
	float grain=drift(v*51.+motif);
	float worn=drift(v*4.3+.17*grain+motif);
	float haze=drift(v*.84+motif);
	vec2 uv=v*tiles;
	vec3 base=texture(original,uv).rgb;
	vec3 tone=paint*base;
	if(wall){
		tone*=.66+.24*haze+.15*grain+.14*worn;
		float height=span.y-v.y;
		float rail=abs(height-.78);
		float stile=abs(fract(v.x*1.6+motif)-.5);
		if(height<.78){
			tone=mix(tone,accent,.18)*(.56+.29*grain+.13*haze);
			tone*=.43+.57*smoothstep(.009,.041,stile);
		}
		tone=mix(tone,vec3(.38,.19,.058)*(.66+.34*grain),1.-smoothstep(.012,.032,rail));
		float moulding=abs(fract(uv.y*.091+motif)-.5);
		tone*=.85+.15*smoothstep(.0,.16,moulding);
		tone*=.75+.25*smoothstep(.03,.52,span.y-abs(v.y));
	}else{
		vec2 plane=span-abs(v);
		float dist=min(plane.x,plane.y);
		if(oak){
			// Stagger boards in courses, adding cut ends, knots and grain.
			vec2 path=motif>.53?v.yx:v;
			float row=floor(path.y*4.);
			float shift=seed_at(vec2(row,19.))*3.;
			vec2 st=vec2((path.x+shift)*.446,path.y*4.);
			float board=seed_at(floor(st)+motif);
			vec2 ends=min(fract(st),1.-fract(st))*vec2(2.24,.25);
			float cut=min(ends.x,ends.y);
			float fibre=drift(vec2(path.x*2.9,path.y*81.+2.6*worn+3.1*haze));
			float end=1.-smoothstep(.004,.011,cut);
			float lip=1.-smoothstep(.007,.016,cut);
			tone=paint*vec3(.70,.429,.238)*(.61+.24*board+.23*fibre+.17*grain+.11*worn);
			tone*=1.+.31*lip-.83*end;
		} else {
			tone*=.72+.24*haze+.17*worn+.14*grain;
		}
		if(workshop==1){
			vec2 tile_pos=v*vec2(.79,1.31);
			tile_pos.x+=.5*mod(floor(tile_pos.y),2.);
			vec2 gap=abs(fract(tile_pos)-.5);
			float plate=min(.5-max(gap.x,gap.y),.92-gap.x-gap.y);
			float cut=smoothstep(.003,.021,plate);
			float polish=.35+.55*cut+.18*seed_at(floor(tile_pos))+.12*grain;
			tone=mix(tone,vec3(.177,.26,.298)*polish,.59);
		}
		if(workshop==2)tone*=vec3(.79,.93,1.18);
		if(workshop==3)tone*=vec3(.91,.73,.65);
		if(workshop==4)tone*=vec3(.74,.73,.91);
		// Marquetry is continuous around corners of the floor slab.
		float strip=abs(dist-.46);
		float trim=1.-smoothstep(.009,.024,abs(strip-.056));
		tone=mix(tone,accent*(.55+.26*worn),.53*(1.-smoothstep(.045,.06,strip)));
		tone=mix(tone,vec3(.45,.26,.093),trim*.82);
		tone*=.43+.51*smoothstep(.035,1.2,dist);
		// Each trade has its own floor inlay. All detail stays inside the border.
		float course=(plane.x<plane.y?v.y:v.x);
		float tile=fract(course*1.45+motif);
		float inset=abs(dist-.61);
		if(workshop==1){
			float lit=(1.-smoothstep(.007,.019,inset))*smoothstep(.06,.14,tile);
			EMISSION=vec3(.026,.48,.59)*lit*(.41+.29*sin(TIME*1.5+course));
		}else if(workshop>1){
			float mark=abs(tile-.5);
			float crest=workshop==2?.027*sin(course*13.):(workshop==3?.21*mark-.055:.039*cos(course*7.));
			float twist=1.-smoothstep(.008,.018,abs(dist-.61-crest));
			tone=mix(tone,accent*.64+vec3(.05),twist*.75);
		}
		if(has_window){
			vec2 pane=vec2(v.x-window-.38*(v.y+span.y),v.y+span.y-2.45);
			vec2 edge=abs(pane);
			float sill=(1.-smoothstep(.68,.87,edge.x))*(1.-smoothstep(.83,1.14,edge.y));
			float split=smoothstep(.012,.088,min(edge.x,edge.y));
			float branches=canopy(v+motif,TIME);
			float sun=sill*(.22+.78*split)*(.32+.47*haze+.57*branches);
			sun+=.16*exp(-.48*dot(pane,pane));
			tone+=mix(vec3(.018,.044,.083),vec3(.285,.18,.085),light)*sun;
		}
	}
	ALBEDO=tone;
	SPECULAR=.22;
	ROUGHNESS=oak?.79:.85;
}
