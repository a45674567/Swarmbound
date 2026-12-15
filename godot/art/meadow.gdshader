shader_type spatial;
render_mode cull_disabled;
uniform float breeze = 1.0;
uniform int swarm_count = 0;
uniform vec2 swarm[42];
varying float cover;

void vertex() {
	float phase = TIME*1.5 + VERTEX.x*.39 + VERTEX.z*.22;
	VERTEX.xz += vec2(sin(phase)+.32*cos(phase*2.7),.35*sin(phase*1.3)) * .105*breeze*UV.x*UV.x;
	// Let blades part where the camera would otherwise hide a moving insect.
	vec2 p = VERTEX.xz - INV_VIEW_MATRIX[2].xz * max(0.,VERTEX.y-.24)/max(.1,INV_VIEW_MATRIX[2].y);
	float near_bug = 2.;
	for (int i=0;i<42;i++) {
		if (i>=swarm_count) { break; }
		vec2 d = p - swarm[i];
		near_bug=min(near_bug,dot(d,d));
	}
	cover = smoothstep(.13,.58,near_bug);
}
void fragment() {
	float pattern = fract(dot(floor(FRAGCOORD.xy), vec2(.75487767,.56984029)));
	if (cover < .99 && pattern > cover+.09) { discard; }
	ALBEDO=COLOR.rgb;
	ROUGHNESS=.86;
}
