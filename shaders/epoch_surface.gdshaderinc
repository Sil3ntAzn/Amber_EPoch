// Shared metre-space noise. Keep the lattice independent of mesh UVs.
float seed_at(vec2 p){
	vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787));
	v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
float drift(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(seed_at(i),seed_at(i+vec2(1,0)),f.x),
		mix(seed_at(i+vec2(0,1)),seed_at(i+1.),f.x),f.y);
}
float canopy(vec2 p,float t){
	vec2 q=p+vec2(.042,.024)*t;
	float leaf=drift(q*1.26)+.36*drift(q*3.8);
	float cloud=drift(q*.245+leaf*.11);
	return smoothstep(.17,.76,cloud*.72+leaf*.22);
}

// Find both nearest stone centres so the seam thickness follows the stones.
vec4 fieldstone(vec2 p) {
	vec2 tile=floor(p), a=vec2(0.), b=a;
	float first=9., second=9., id=0.;
	for(int y=-1;y<=1;y++){
		for(int x=-1;x<=1;x++){
			vec2 k=tile+vec2(float(x),float(y));
			vec2 v=p-k-.13-.74*vec2(seed_at(k),seed_at(k+91.));
			float d=dot(v,v);
			if (d<first){
				b=a;second=first;a=v;first=d;id=seed_at(k+27.);
			} else if(d<second){
				b=v;second=d;
			}
		}
	}
	vec2 n=b-a;
	return vec4((second-first)/max(.15,2.*length(n)),id,normalize(n+.0001));
}
