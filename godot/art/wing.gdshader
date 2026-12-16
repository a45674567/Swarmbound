shader_type spatial;
render_mode cull_disabled, unshaded, depth_prepass_alpha;
void fragment(){
	vec2 p = UV;
	float v = abs(p.y-.47+.09*sin(3.*p.x));
	float branch = abs(fract(p.x*3.8-p.y*.73)-.5);
	float vein = min(v, min(min(p.y,1.-p.y),branch*.46));
	float edge = 1.-smoothstep(.008,.029,vein);
	float iridescence = .5+.5*sin(p.x*9.+p.y*6.);
	ALBEDO = mix(vec3(.53,.86,.98),vec3(1.,.94,.81),iridescence)+edge*.29;
	ALPHA = .55+edge*.41;
}
