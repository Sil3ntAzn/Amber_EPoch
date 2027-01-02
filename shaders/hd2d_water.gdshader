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
	// The water sheet crosses the whole catchment. Bend the shoreline in
	// world space without crossing the middle of a walkable bank tile.
	float meander=.23*(ripple(p*1.06)-.5)+.13*(ripple(p*4.2)-.5)+.05*(ripple(p*13.)-.5);
	float shore=distance_to_land+meander+.032*lapping+.043*(small-.5);
	if(cut_land && shore<-.036){discard;}
	float sand=1.-smoothstep(.15,2.42,shore);
	vec2 refract_uv=p+vec2(bend*.11+.07*small,.15*crest+.048*sin(2.*t+3.*p.x));
	float shelf=ripple(refract_uv*.58);
	float pebbles=ripple(refract_uv*5.6)*.42+ripple(refract_uv*13.)*.38+ripple(refract_uv*24.)*.2;
	float depth=clamp(.26+.54*sand+.39*shelf+.23*bend,.04,1.);
	vec3 tide=mix(deep_color*.74,shallow_color*1.23,depth);
	vec3 bed=mix(deep_color*.65,shallow_color*1.6+vec3(.18,.12,.06),smoothstep(.23,.84,pebbles));
	tide=mix(tide,bed,.52*sand*sand);
	// Moving light on the bed is refracted twice, at different speeds.
	vec2 c=refract_uv*3.9+vec2(.5*sin(t*.91+p.y),.44*cos(p.x*3.-t*.75));
	float net=sin(c.x+cos(c.y+t*.58))+sin(c.y+cos(c.x*.78-t*.56))+.45*sin(c.y+c.x-t*.61);
	float lens=1.-smoothstep(.0,.29,abs(net));
	tide+=shallow_color*(.5+pebbles)*lens*(.05+.29*sand);
	vec2 windswept=p*vec2(.83,4.1)+vec2(1.6*bend,crest);
	float sky=ripple(windswept*.58+vec2(.2*t,.05*t));
	float streak=ripple(windswept*vec2(1.63,2.38)+small*.96);
	float shade=1.-smoothstep(.04,1.16,shore+(streak-.5)*.56);
	// Far banks are reflected down toward the camera in broken ripples.
	float reflection=0.;
	if(shore_bounds.z>0.){
		vec2 mirror=p-vec2(.15*(small-.5),.78+.25*sky+.67*streak);
		reflection=1.-smoothstep(.073,.25,texture(shore_map,(mirror-shore_bounds.xy)/shore_bounds.zw).r);
	}
	float darkness=max(shade*.65,reflection*.79);
	// Break the reflection up along the current, preserving clear shallows.
	float eddy=ripple(p*vec2(2.34,5.1)+vec2(bend,crest)+.12*t);
	tide*=mix(vec3(.72,.83,.92),vec3(1.16,1.14,1.18),eddy);
	tide+=vec3(.074,.126,.131)*sand*pow(max(0.,1.-abs(net)*.81),6.)*pebbles;
	tide*=1.-darkness;
	float grazing=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float sheen=smoothstep(.52,.89,.64*sky+.21*crest+.23*streak);
	float gleam=smoothstep(.7,.9,.41*small+.38*streak+.21*crest);
	tide=mix(tide,sky_reflect_color,(sheen*.27+grazing*.29+gleam*.32)*sparkle_strength*(1.-darkness*.76));
	tide+=shallow_color*max(0.,crest-.46)*.56;
	float lace=1.-smoothstep(.006,.051,abs(shore-.06-.039*lapping));
	float wash=1.-smoothstep(.005,.039,abs(shore-.21-.07*lapping));
	tide=mix(tide,foam_color,(lace*.62+wash*.32)*smoothstep(.28,.82,small*.54+pebbles*.46));
	// Narrow sun glints appear in loose moving groups, with a soft halo.
	vec2 uv=(p+vec2(.062*sin(t*1.18+p.y),.032*sin(p.x*1.7+t)+.03*bend))*vec2(3.2,4.5);
	vec2 cell=floor(uv);
	vec2 point=vec2(random_at(cell),random_at(cell+58.4));
	vec2 v=fract(uv)-.19-.62*point;
	float r=length(v*vec2(.87,1.14));
	float pulse=sin(t*(1.54+point.x*1.75)+point.y*47.)*.5+.5;
	float star=1.-smoothstep(.02,.143,r);
	float glint=(star*3.67+.62*(1.-smoothstep(.04,.33,r)));
	float sun=glint*smoothstep(.67,1.,pulse)*smoothstep(.39,.77,sky*.45+crest*.55)*sparkle_strength*(1.-darkness);
	ALBEDO=tide*.58;
	EMISSION=tide*.36+sky_reflect_color*gleam*.43*sparkle_strength+vec3(.87,1.4,1.66)*sun;
	float ripple_x=clamp(dFdx(crest)*2.,-.18,.18);
	float ripple_z=clamp(dFdy(crest)*1.5,-.17,.17);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(ripple_x,0.,ripple_z));
	ROUGHNESS=.41;
}
