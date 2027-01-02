shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 target_resolution = vec2(480.0, 270.0); // Legacy/optional coarse snap target
uniform float outline_threshold : hint_range(0.05, 0.5) = 0.16;
uniform float outline_strength : hint_range(0.0, 1.0) = 0.45;
uniform bool preserve_native_hd2d_clarity = true;

// A shallow focal plane outside the sprite band. The entire pass draws
// below controls and before dialogue, so text keeps its native pixels.
uniform float field_lens = 0.;
vec3 landscape(vec2 uv, vec3 sharp){
	vec2 xy=(uv-.5)*2.;
	float rim=smoothstep(.13,1.76,dot(xy,xy));
	float far=1.-smoothstep(-.087,.253,uv.y);
	float near=smoothstep(.73,1.04,uv.y);
	float stop=field_lens*(far+.86*near+.21*rim);
	vec3 lens=textureLod(screen_texture,uv,1.45*stop).rgb;
	vec3 col=mix(sharp,lens,smoothstep(.015,.63,stop));
	vec3 broad=textureLod(screen_texture,uv,3.4).rgb;
	float luma=dot(col,vec3(.2126,.7152,.0722));
	float daylight=smoothstep(.07,.44,luma);
	// Local contrast at the scale of a course of stone. Limit lift around
	// hard outlines and bright windows so sprites keep their ink.
	vec3 detail=clamp(col-broad,vec3(-.075),vec3(.075));
	col+=detail*.31*field_lens*(1.-min(1.,stop));
	col=mix(vec3(luma),col,1.+.105*field_lens);
	col-=field_lens*vec3(.065,.060,.052)*smoothstep(.03,.28,luma)*(1.-smoothstep(.39,.68,luma));
	col*=mix(vec3(1.),mix(vec3(.97,.99,1.045),vec3(1.06,1.038,1.018),daylight),field_lens);
	col*=1.-rim*(.13+.16*field_lens);
	col+=max(vec3(0.),broad-.66)*.16+far*field_lens*vec3(.057,.064,.066)*daylight;
	return clamp(col,vec3(0.),vec3(1.));
}

void fragment() {
	if (preserve_native_hd2d_clarity) {
		// Preserve razor-sharp native HD-2D pixel density for 80x80 NPCs, character faces & signs!
		// Uses native SCREEN_PIXEL_SIZE with a high threshold so only bold 3D silhouettes receive
		// a subtle 1px ink accent without ever smudging character eyes or pixel-art sprites.
		vec4 col = texture(screen_texture, SCREEN_UV);
		vec2 step_uv = SCREEN_PIXEL_SIZE;
		float l_c = dot(col.rgb, vec3(0.299, 0.587, 0.114));
		float l_r = dot(texture(screen_texture, SCREEN_UV + vec2(step_uv.x, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
		float l_d = dot(texture(screen_texture, SCREEN_UV + vec2(0.0, step_uv.y)).rgb, vec3(0.299, 0.587, 0.114));
		float edge = max(abs(l_c - l_r), abs(l_c - l_d));
		float hi_thresh = max(outline_threshold, 0.32);
		if (edge > hi_thresh) {
			col.rgb *= (1.0 - outline_strength * 0.14);
		}
		if (field_lens>0.) col.rgb=landscape(SCREEN_UV,col.rgb);
		COLOR = col;
	} else {
		vec2 pixel_uv = (floor(SCREEN_UV * target_resolution) + 0.5) / target_resolution;
		vec2 step_uv = 1.0 / target_resolution;

		vec4 col = texture(screen_texture, pixel_uv);

		// Lightweight edge detection for crisp dark pixel outlines on 3D props
		float l_c = dot(col.rgb, vec3(0.299, 0.587, 0.114));
		float l_r = dot(texture(screen_texture, pixel_uv + vec2(step_uv.x, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
		float l_d = dot(texture(screen_texture, pixel_uv + vec2(0.0, step_uv.y)).rgb, vec3(0.299, 0.587, 0.114));

		float edge = max(abs(l_c - l_r), abs(l_c - l_d));
		if (edge > outline_threshold) {
			col.rgb *= (1.0 - outline_strength);
		}

		COLOR = col;
	}
}
