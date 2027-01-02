shader_type spatial;
render_mode diffuse_lambert;
#include "res://shaders/epoch_surface.gdshaderinc"
uniform vec3 mineral : source_color;
uniform float phase;
uniform int kind;
varying vec2 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
	vec2 q=p+phase;
	float broad=drift(.31*q);
	float mass=drift(q*1.28+.7*broad);
	float pore=drift(q*10.+mass);
	float fleck=drift(q*29.);
	float bed=.31+.33*broad+.25*mass+.18*pore+.21*fleck;
	if(kind==0){
		vec3 light=mix(vec3(.41,.56,.69),vec3(1.12,1.02,.78),canopy(q,TIME));
		ALBEDO=mix(mineral*vec3(.23,.41,.27),mineral*vec3(.94,.97,.49),mass)*bed*light;
		ROUGHNESS=.94;
	}else if(kind==1){
		// Dirty molten seams flow between islands of cooler, solid crust.
		float haze=drift(q*1.38+TIME*vec2(.06,-.13));
		vec4 shelf=fieldstone(q*.82+.33*mass+.24*haze+.06*pore);
		float heat=(1.-smoothstep(.009,.17,shelf.x+.06*pore))*(.27+.66*haze+.18*mass);
		vec3 melt=mix(mineral,vec3(1.,.64,.14),smoothstep(.42,.86,heat));
		ALBEDO=vec3(.056,.023,.025)*bed;
		EMISSION=melt*heat*1.9+mineral*.083*mass;
		ROUGHNESS=.72;
	}else if(kind==3){
		// Overlapping curved clay roof courses. Soot gathers beneath the lower lip.
		vec2 tile=p*vec2(2.5,2.85);
		float ridge=.5+.5*cos(6.283185*tile.x);
		tile.y+=.19*ridge+.035*pore;
		float stain=seed_at(floor(tile));
		float lip=fract(tile.y);
		float shadow=smoothstep(.015,.17,lip);
		vec3 clay=mix(vec3(.064,.035,.029),mineral,.39+.43*stain);
		clay*=bed*(.42+.53*ridge+.19*broad)*(.34+.66*shadow);
		clay+=vec3(.13,.065,.032)*smoothstep(.89,.99,lip)*(.23+ridge);
		ALBEDO=clay;
		ROUGHNESS=.79;
	}else if(kind==5){
		// Dark insulating channels with a travelling blue charge.
		vec2 plate=p*vec2(.66,.94);
		plate.x+=floor(plate.y)*.5;
		vec2 a=abs(fract(plate)-.5);
		float d=max(max(a.x,a.y),a.x+a.y-.37);
		float cut=1.-smoothstep(.464,.5,d);
		float core=1.-smoothstep(.003,.018,abs(d-.421));
		ALBEDO=mineral*bed*(.09+(.33+.38*seed_at(floor(plate)))*cut);
		EMISSION=vec3(.061,.36,.52)*core*(.18+pow(.5+.5*sin(2.4*q.y+TIME*1.85),6.));
		METALLIC=.44;
		ROUGHNESS=.53;
	}else{
		vec4 shale=fieldstone(q*.83+.26*mass+.12*pore);
		float layer=smoothstep(.0,.089,shale.x);
		vec3 hue=kind==4?mix(mineral,vec3(.15,.149,.14),.56):mineral;
		ALBEDO=hue*bed*(.29+.41*shale.y+.33*layer+.08*(1.-smoothstep(.07,.13,shale.x)));
		ROUGHNESS=.86;
	}
	// The ground recedes into the shaded horizon, leaving the dais as the focal point.
	ALBEDO*=1.-.62*smoothstep(8.,23.,length(p));
}
