shader_type spatial;
void fragment() {
	vec2 p = UV*vec2(39.,46.);
	float ripple = sin(p.y*3.1+sin(p.x*.8+TIME*.77)*.8+TIME)*cos(p.x+.42*TIME);
	float depth = .5 + .2*sin(p.x*.4+p.y*.25)+.26*sin(p.y*.66);
	ALBEDO = mix(vec3(.14,.32,.37),vec3(.34,.57,.57),depth)+vec3(.055)*pow(max(0.,ripple),8.);
	ROUGHNESS = .28;
}
