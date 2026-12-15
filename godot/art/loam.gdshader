shader_type spatial;
varying vec2 dirt;
void vertex() {
	dirt=VERTEX.xz;
}
float grain(vec2 p){
	vec3 a=fract(p.xyx*vec3(.1031,.103,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
void fragment(){
	vec2 uv=dirt*13.;
	float grit=grain(floor(uv));
	float fleck=smoothstep(.72,1.,grit)*(1.-smoothstep(.05,.29,length(fract(uv)-.5)));
	float shade=.97+.06*grain(floor(uv*2.))+.16*fleck;
	ALBEDO=COLOR.rgb*shade;
	ROUGHNESS=.91;
}
