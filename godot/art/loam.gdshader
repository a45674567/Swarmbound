shader_type spatial;
uniform sampler2D soil : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 dirt;
void vertex() {
	dirt=VERTEX.xz;
}
void fragment(){
	vec2 uv = dirt*.149;
	// Two rotated scales break up repeats. Derivatives supply relief at close range.
	vec3 coarse = texture(soil,uv).rgb;
	vec3 fine = texture(soil,mat2(vec2(1.7,1.3),vec2(-1.3,1.7))*uv).rgb;
	vec3 grit = mix(coarse,fine,.33);
	float relief = dot(grit,vec3(.46,.44,.1));
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 ax = cross(dy,NORMAL);
	vec3 ay = cross(NORMAL,dx);
	float det = dot(dx,ax);
	vec3 slope = sign(det)*(ax*dFdx(relief)+ay*dFdy(relief));
	NORMAL = normalize(abs(det)*NORMAL-.018*slope);
	ALBEDO = COLOR.rgb * clamp(vec3(.97)+(grit-vec3(.55,.286,.126))*2.12,vec3(.49),vec3(1.65));
	ROUGHNESS=.95;
}
