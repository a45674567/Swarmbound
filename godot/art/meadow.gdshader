shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tissue : filter_linear_mipmap, repeat_disable;
uniform sampler2D motion : filter_linear, repeat_disable;
uniform float breeze = 1.0;
varying vec2 projected;
varying vec3 tint;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec2 axis = INV_VIEW_MATRIX[2].xz / max(.25,INV_VIEW_MATRIX[2].y);
	float height = world.y-MODEL_MATRIX[3].y;
	float bend = smoothstep(.0,1.64,height);
	// The projected and physical footprints use the same small dynamic texture.
	// Cost is constant even when all forty insects are fighting together.
	projected = (world.xz - axis * max(.0,height-.26))/vec2(32.,20.);
	vec2 slope = vec2(0.);
	if (height>.08 && height<1.6) {
		vec2 p=world.xz/vec2(32.,20.);
		vec2 r=vec2(1./256.,0.);
		vec2 u=vec2(0.,1./160.);
		slope = vec2(textureLod(motion,p-r,0.).r-textureLod(motion,p+r,0.).r,
					 textureLod(motion,p-u,0.).r-textureLod(motion,p+u,0.).r);
	}
	float phase=TIME*1.48+world.x*.68+world.z*.46;
	vec2 wind=vec2(sin(phase)+.26*sin(phase*2.5),.34*cos(.83*phase));
	vec2 delta=bend*(.084*wind*breeze+.22*slope);
	// Transform back to mesh space, retaining the instance's local pivot.
	mat3 rot=mat3(MODEL_MATRIX);
	VERTEX+=vec3(delta.x,0.,delta.y)*rot/max(.001,dot(rot[0],rot[0]));
	tint=mix(vec3(1.),INSTANCE_CUSTOM.rgb,max(INSTANCE_CUSTOM.a,
		step(.51,UV.y)*step(UV.x,.49)));
}

void fragment() {
	float pattern = fract(dot(floor(FRAGCOORD.xy),vec2(.75487767,.56984029)));
	vec3 sample_data = texture(tissue,UV).rgb;
	vec3 normal = FRONT_FACING ? NORMAL : -NORMAL;
	vec2 slope = vec2(dFdx(sample_data.g),dFdy(sample_data.g));
	normal = normalize(normal-vec3(slope*1.8,0.));
	vec2 marker = texture(motion,projected).rg;
	float cover = max(marker.r*.93,marker.g*.69);
	if (cover>.04 && pattern<cover) { discard; }
	NORMAL=normal;
	vec3 paint=pow(COLOR.rgb,vec3(.45455))*tint;
	ALBEDO=paint*(.53+.92*sample_data.r);
	ROUGHNESS=sample_data.b;
	EMISSION=ALBEDO*(.054+.062*(1.-abs(dot(VIEW,normal))));
}

void light() {
	float facing=dot(NORMAL,LIGHT);
	float front=max(.0,facing*.88+.12);
	float back=max(.0,-facing*.48);
	DIFFUSE_LIGHT+=ATTENUATION*LIGHT_COLOR*(vec3(front)+vec3(.93,1.,.42)*back)/PI;
	float shine=pow(max(.0,dot(NORMAL,normalize(LIGHT+VIEW))),28.);
	SPECULAR_LIGHT+=ATTENUATION*LIGHT_COLOR*.11*shine*(1.-ROUGHNESS);
}
