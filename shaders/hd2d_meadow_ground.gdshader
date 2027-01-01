shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 base_tint : source_color = vec4(0.64, 0.70, 0.52, 1.0);
uniform vec4 sunlit_tint : source_color = vec4(0.84, 0.88, 0.56, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.46, 0.56, 0.42, 1.0);
uniform vec2 uv_tile_scale = vec2(24.0, 18.0);
uniform float mineral_floor : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_val : hint_range(0.2, 1.0) = 0.94;
varying vec3 v_world_pos;
#include "res://shaders/epoch_surface.gdshaderinc"

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = v_world_pos.xz;
	float grain = drift(p*24.);
	float moss = drift(p*3.4);
	float clump = drift(p*.87+.26*moss);
	float patch = drift(p*.24+clump*.22);
	vec2 uv = UV*uv_tile_scale;
	vec2 varied = uv+mix(vec2(.068*(clump-.5),.12*(moss-.5)),vec2(0.),mineral_floor);
	vec3 a = texture(albedo_tex,varied).rgb;
	vec3 b = texture(albedo_tex,vec2(varied.y,-varied.x)*.732+vec2(.31,.67)).rgb;
	vec3 tex = mix(a,b,smoothstep(.27,.72,clump)*.64);
	float exposure = patch*.46+clump*.28+moss*.16+grain*.1;
	vec3 tint = mix(moss_tint.rgb,base_tint.rgb,smoothstep(.18,.54,exposure));
	tint = mix(tint,sunlit_tint.rgb,smoothstep(.48,.84,exposure));
	tex = mix(tex,vec3(.26)+tex*.6,mineral_floor);
	float light = canopy(p,TIME);
	vec3 sun = mix(vec3(.51,.61,.71),vec3(1.18,1.06,.91),light);
	ALBEDO = tex*tint*sun*(1.05+.36*moss+.36*grain);
	EMISSION = ALBEDO*(.10*mineral_floor);
	ROUGHNESS = roughness_val;
	SPECULAR = .08;
}
