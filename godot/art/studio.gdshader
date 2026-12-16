shader_type canvas_item;
render_mode unshaded;

// Projected claw positions and the major axis of the specimen's floor shadow.
uniform vec2 contacts[6];
uniform vec2 floor_center;
uniform vec2 axis;
uniform float aspect = 1.34;
uniform float airborne = 0.0;

float falloff(vec2 p) {
	return exp2(-dot(p,p));
}
void fragment(){
	vec2 scale = vec2(aspect,1.);
	vec2 p = (UV-.5)*scale;
	float edge = length(p*vec2(.796,1.));
	float alpha = 1.-smoothstep(.39,.505,edge);
	float sweep = smoothstep(.46,.89,UV.y);
	float pool = falloff((p-vec2(-.19,.1))*vec2(1.76,2.57));
	vec3 bg = mix(vec3(.146,.105,.105),vec3(.42,.316,.24),pool);
	bg += vec3(.204,.161,.118)*sweep;
	vec2 q = (UV-floor_center)*scale;
	float shadow = falloff((q-vec2(.04,0.))*vec2(3.78,12.2));
	vec2 along = normalize(axis*scale);
	vec2 floor_pos = vec2(q.x,5.7*q.y);
	vec2 body = vec2(dot(floor_pos,along),dot(floor_pos,vec2(-along.y,along.x)));
	shadow += .79*falloff(body*vec2(3.,6.));
	for(int i=0; i<6; i++) {
		vec2 d = (UV-contacts[i])*scale;
		shadow += (1.-airborne)*(1.32*falloff(d*vec2(29.,102.)) + .5*falloff((d-vec2(.03,.003))*vec2(13.,59.)));
	}
	bg *= exp2(-shadow*(1.13-.57*airborne));
	float grain = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	bg += (grain-.5)*(.009+sweep*.022);
	COLOR = vec4(bg,alpha);
}
