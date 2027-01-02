shader_type spatial;
render_mode diffuse_lambert;
#include "res://shaders/epoch_surface.gdshaderinc"

uniform sampler2D original : source_color, repeat_enable, filter_linear;
uniform vec3 paint : source_color;
uniform float metal = 0.;
uniform bool shingles = false;
uniform vec3 tiling = vec3(1.);
varying vec3 p;
varying vec3 direction;
void vertex() {
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	direction=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 axes=abs(direction);
	vec2 wall=vec2(axes.x>axes.z?p.z:p.x,-p.y);
	vec2 uv=axes.y>.62?p.xz:wall;
	float cloud=drift(uv*.78+vec2(4.,6.));
	float fleck=drift(uv*19.);
	float patina=drift(uv*3.6+cloud*.67);
	vec3 base=texture(original,uv*tiling.xy).rgb;
	vec3 tone=base*paint;
	if(shingles){
		// Split courses run perpendicular to the ridge. Each tile casts
		// a narrow shadow over the lip below it, even on tiny dormers.
		vec2 slope=axes.x>axes.z?vec2(p.z,sign(direction.x)*p.x):vec2(p.x,sign(direction.z)*p.z);
		slope.y=slope.y*.71-p.y*.76;
		vec2 grid=slope*vec2(3.55,4.1);
		grid.x+=.5*mod(floor(grid.y),2.);
		float tile=seed_at(floor(grid));
		vec2 local=fract(grid);
		float curve=4.*local.x*(1.-local.x);
		float end=local.y+.06*(1.-curve);
		float rim=smoothstep(.82,.94,end)*(1.-smoothstep(.94,1.,end));
		float seam=smoothstep(0.,.063,min(local.x,1.-local.x))*smoothstep(.008,.12,local.y);
		float relief=(.46+.54*seam)*(.53+.27*local.y+.19*curve+.29*tile+.32*rim);
		tone=paint*(.55+.21*base)*relief;
		tone=mix(tone,vec3(.14,.15,.095),.33*smoothstep(.68,.91,cloud*.6+patina*.4));
	}
	if(!shingles){
		// Discoloration from roof runoff and a darker, damp plinth.
		float streak=drift(uv*vec2(14.,.74)+cloud*.56);
		tone*=.76+.21*streak+.16*cloud;
		tone=mix(tone,tone*vec3(.56,.72,.58),.68*(1.-smoothstep(.12,.65,p.y+.26*patina)));
	}
	vec3 shade=mix(vec3(.55,.61,.72),vec3(1.03,1.01,.94),canopy(p.xz+p.y*.31,TIME));
	tone*=.7+.17*fleck+.16*patina+.21*cloud;
	ALBEDO=tone*shade*(.59+.41*smoothstep(.02,1.35,p.y));
	ROUGHNESS=.81-.32*metal;
	METALLIC=metal;
	SPECULAR=.26;
}
