shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, diffuse_lambert, specular_disabled;

// This coordinate system is shared by adjoining river segments. The red
// channel stores distance to the bank in metres, biased by one metre.
uniform sampler2D shore_map : filter_linear, repeat_disable, hint_default_white;
uniform vec4 shore_bounds = vec4(0.0);
uniform vec2 flow = vec2(0.18, 0.42);
uniform vec3 deep_color : source_color = vec3(0.04, 0.22, 0.38);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.56, 0.68);
uniform vec3 sky_reflect_color : source_color = vec3(0.76, 0.90, 0.98);
uniform vec3 foam_color : source_color = vec3(0.90, 0.98, 1.0);
uniform float sparkle_strength : hint_range(0.0, 2.0) = 0.68;
uniform float shore_foam_strength : hint_range(0.0, 1.0) = 0.0;
uniform float basin = 0.0;
uniform bool cut_land = false;
varying vec2 world;

float random_at(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float ripple(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(random_at(i),random_at(i+vec2(1.,0.)),f.x),
		mix(random_at(i+vec2(0.,1.)),random_at(i+vec2(1.,1.)),f.x),f.y);
}
void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
void fragment() {
	vec2 p=world;
	float t=TIME;
	vec2 q=p-flow*t;
	float bend=ripple(q*.63)-.5;
	vec2 wave=q+vec2(.19*sin(q.y*2.1+t*.41)+bend*.38,.16*sin(q.x*1.7-t*.62)+bend*.49);
	float crest=ripple(wave*vec2(1.15,5.4)+vec2(0.,.5*t));
	float small=ripple(wave*vec2(2.7,12.8)-vec2(t*.41,t*.34));
	float lapping=sin(t*1.8+p.x*2.0+p.y*.83+bend*4.6);
	float distance_to_land=5.;
	if (shore_bounds.z>0.) {
		distance_to_land=texture(shore_map,(p-shore_bounds.xy)/shore_bounds.zw).r*7.0-1.0;
	} else if (shore_foam_strength>0.) {
		distance_to_land=10.*min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	}
	if (basin>0.) {
		vec2 pond=UV*2.-1.;
		distance_to_land=(1.-length(pond))*basin+.06*sin(pond.x*7.+pond.y*5.);
	}
	if (cut_land && distance_to_land < -.035+.035*lapping) { discard; }
	float shore=distance_to_land+.06*lapping+.1*(crest-.5)+.044*(small-.5);
	float sand=1.-smoothstep(-.2,2.25,shore);
	float shoal=ripple(p*.34+.09*bend);
	float visible=clamp(sand*.79+.12+.28*shoal+.17*bend,0.,1.);
	vec3 tide=mix(deep_color*.67,shallow_color*1.19,visible);
	// Submerged light caustics move more slowly than the surface.
	vec2 s=p*1.73+vec2(.51*bend+.18*sin(t+p.y),.13*cos(p.x*4.-t));
	float band=sin(s.x*2.3+cos(s.y*1.78+t*.52)) + sin(s.y*2.9+cos(s.x*1.7-t*.63));
	float lens=1.-smoothstep(.015,.23,abs(band+.35*sin(s.x+s.y+t*.7)));
	tide+=vec3(.08,.32,.27)*lens*(.07+sand*.34);
	tide+=vec3(.02,.16,.18)*smoothstep(.28,.93,crest)*(.26+visible*.38);
	// A reflected strip of sky broken up by the current. Dark foliage is
	// reflected back along the shoreline and fades in deeper water.
	float sky=ripple(p*vec2(.35,.62)+vec2(bend*.51+.09*t,.55*crest));
	float bank_shadow=(1.-smoothstep(.02,1.25,distance_to_land+.36*(small-.5)))*(.16+.42*sky);
	tide*=1.-bank_shadow;
	float grazing=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float sheen=smoothstep(.43,.94,sky+.19*crest);
	float light_line=1.-smoothstep(.0,.062,abs(crest*.83+small*.17-.68));
	float gleam=smoothstep(.73,.91,.61*small+.39*crest);
	float light=clamp(grazing*.32+sheen*.095+light_line*(.04+.19*sheen)+gleam*.46,0.,.8);
	tide=mix(tide,sky_reflect_color,light*sparkle_strength);
	float runup=.07+.044*sin(t*2.4+3.6*bend);
	float foam=(1.-smoothstep(runup,runup+.074,shore))*smoothstep(-.1,0.,shore);
	float lace=(1.-smoothstep(.012,.06,abs(shore-runup-.16-.06*lapping)))*smoothstep(.32,.77,small);
	float froth=clamp(foam*(.51+.34*small)+lace*.57,0.,.92);
	tide=mix(tide,foam_color,froth);
	// Short-lived sun points. Independent phases stop whole wave fronts flashing together.
	vec2 mote=(p+vec2(sin(t*.86+p.y)*.05,.04*sin(p.x*1.1+t)))*vec2(1.68,2.67);
	vec2 cell=floor(mote);
	vec2 point=vec2(random_at(cell),random_at(cell+58.4));
	float r=length(fract(mote)-.12-.76*point);
	float pulse=sin(t*(1.33+point.x*1.14)+point.y*47.)*.5+.5;
	float sun=(1.-smoothstep(.014,.087,r))+.36*(1.-smoothstep(.012,.26,r));
	sun*=smoothstep(.75,1.,pulse)*(.24+.76*smoothstep(.1,.63,crest))*sparkle_strength;
	ALBEDO=tide*.53;
	EMISSION=tide*.37+sky_reflect_color*gleam*.26*sparkle_strength+vec3(.63,1.18,1.53)*sun;
	ROUGHNESS=.41;
}
