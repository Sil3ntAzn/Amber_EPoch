shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float wind=.043;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.x+=wind*UV.y*(sin(p.z*1.7+p.x*.8+TIME*1.95)+.49*sin(TIME*2.7+p.z*4.2));
}
void fragment(){
	ALBEDO=COLOR.rgb*mix(.55,1.23,UV.y);
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(.15,1.,.08));
	ROUGHNESS=.91;
}
