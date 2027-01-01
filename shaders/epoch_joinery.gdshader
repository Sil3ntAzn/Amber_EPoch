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
		tone*=.74+.18*haze+.12*grain+.13*worn;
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
		// Marquetry is continuous around corners of the floor slab.
		float strip=abs(dist-.46);
		float trim=1.-smoothstep(.009,.024,abs(strip-.056));
		tone=mix(tone,accent*(.55+.26*worn),.53*(1.-smoothstep(.045,.06,strip)));
		tone=mix(tone,vec3(.45,.26,.093),trim*.82);
		tone*=.52+.45*smoothstep(.035,.96,dist);
		if(has_window){
			vec2 pane=vec2(v.x-window-.38*(v.y+span.y),v.y+span.y-2.45);
			vec2 edge=abs(pane);
			float sill=(1.-smoothstep(.68,.87,edge.x))*(1.-smoothstep(.83,1.14,edge.y));
			float split=smoothstep(.012,.088,min(edge.x,edge.y));
			float sun=sill*(.22+.78*split)*(.66+.47*haze);
			tone+=mix(vec3(.018,.044,.083),vec3(.285,.18,.085),light)*sun;
		}
	}
	ALBEDO=tone;
	SPECULAR=.22;
	ROUGHNESS=oak?.79:.85;
}
