shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float haze : hint_range(0.,1.) = .55;
uniform vec3 wash : source_color = vec3(.88,.94,1.);
uniform float softness = 1.;
void fragment(){
	vec2 p=SCREEN_UV;
	float back=1.-smoothstep(-.07,.43,p.y);
	float front=smoothstep(.71,1.075,p.y);
	float edge=dot(p-.5,p-.5);
	float blur=max(back,front)+.32*smoothstep(.19,.5,edge);
	vec3 c=textureLod(frame,p,min(3.4,2.25*softness*blur)).rgb;
	vec3 halo=textureLod(frame,p,3.8).rgb;
	c+=max(halo-vec3(.49),vec3(0.))*.26;
	c=mix(c,wash,haze*(back*.27+.028));
	c*=.966-.41*smoothstep(.075,.54,edge);
	COLOR=vec4(c,1.);
}
