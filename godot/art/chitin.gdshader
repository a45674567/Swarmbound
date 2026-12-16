shader_type spatial;
render_mode cull_disabled;
varying vec3 local;
varying vec3 flags;

void vertex() {
	local=VERTEX;
	flags=INSTANCE_CUSTOM.rgb;
}

float hash(vec2 p) {
	return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));
}

// Sparse tapered marks in local space. The polished scratch lip is brighter
// than its trough. Fade both out before their spacing hits one pixel.
float scuffs(vec2 p) {
	vec2 cell=floor(p);
	float seed=hash(cell);
	vec2 q=fract(p)-.5;
	float y=q.y+q.x*(2.*seed-1.54)+.36*(hash(cell+3.)-.5);
	float weight=(1.-smoothstep(.05,.39,abs(q.x)))*smoothstep(.52,.85,seed);
	return weight*(smoothstep(.008,.11,abs(y)) - smoothstep(.012,.103,abs(y+.078)));
}

void fragment() {
	// Imported GLB vertex paint is linear. Compatibility shades in display space.
	vec3 base=pow(COLOR.rgb,vec3(.45455));
	float brightness=max(max(base.r,base.g),base.b);
	if (flags.x>.5) {
		base=mix(vec3(.08,.01,.06),vec3(1.,.17,.08),smoothstep(.06,.56,brightness));
		if(flags.z>.5 && brightness>.79) base=vec3(1.,.72,.17);
	}
	vec2 grainUV=local.xy+local.z*vec2(.85,-.74);
	float footprint=length(fwidth(grainUV));
	float detail=1.-smoothstep(.004,.016,footprint);
	float grain=(hash(floor(grainUV*433.))-.5)*detail;
	float wear=0.;
	float trim=0.;
	float eye=step(.90,UV.x)*(1.-step(1.5,UV.x));
	if (UV.x>1.5) {
		vec2 p=vec2((UV.x-2.)*1.55,1.-UV.y);
		float d=min(length(p-vec2(.418,.31))-.108,length(p-vec2(.814,.149))-.097);
		d=min(d,length(p-vec2(.76,.586))-.122);
		d=min(d,length(p-vec2(1.147,.356))-.125);
		d=min(d,length(p-vec2(1.224,.809))-.089);
		float feather=max(.002,fwidth(d)*.62);
		base=mix(vec3(.035,.026,.038),base,smoothstep(-feather,feather,d));
	}
	vec3 n=NORMAL;
	float edge=1.-clamp(dot(n,VIEW),0.,1.);
	float fresnel=edge*edge*edge;
	// Main carapace plates are unwrapped from the raised rim to the joint.
	if (UV.x>.42 && UV.x<.58) {
		float t=1.-UV.y;
		trim=(1.-smoothstep(.004,.036,abs(t-.031)))*(.74+.26*detail);
		base*=.72+.31*smoothstep(.02,.22,t)-.34*smoothstep(.55,.97,t);
	}
	if (detail>.001) {
		vec2 streak=vec2(grainUV.x-.36*grainUV.y,grainUV.y+.36*grainUV.x);
		wear=(scuffs(streak*vec2(12.,38.))+.61*scuffs(grainUV.yx*vec2(17.,41.)))*detail;
	}
	if (eye>.5) {
		// Staggered ommatidia, visible only in the macro view.
		vec2 p=grainUV*155.;
		p.x+=mod(floor(p.y),2.)*.5;
		float facet=1.-smoothstep(.18,.49,length(fract(p)-.5));
		base=vec3(.044,.026,.019)+vec3(.13,.103,.089)*facet*detail;
		wear=0.;
	}
	// Dark blue bounce under the plates, warm sunlight on the upper bevels.
	float top=smoothstep(-.54,.63,n.y);
	base*=mix(vec3(.46,.55,.64),vec3(1.10,1.15,1.19),top);
	base*=1.+.18*grain+.33*wear;
	vec3 brass=vec3(1.,.73,.29);
	base=mix(base,brass,trim*.84);
	float glint=smoothstep(.83,.997,dot(n,normalize(vec3(-.7,.65,.16))));
	float rim=smoothstep(-.13,.94,dot(n,normalize(vec3(-.77,.72,.0))));
	float sky=smoothstep(.67,.99,dot(n,normalize(vec3(.42,.86,.24))));
	vec3 light=vec3(1.,.62,.19)*(glint*.67+fresnel*rim*.65+trim*.27);
	light+=vec3(.22,.19,.14)*fresnel+base*fresnel*.55;
	light+=vec3(.16,.23,.28)*sky*(.55+grain*.17);
	ALBEDO=mix(base,vec3(1.,.92,.69),flags.y);
	ROUGHNESS=.33+.24*grain-.22*wear-.16*eye;
	EMISSION=base*(.035+.09*top)+light;
}

void light() {
	float diffuse=clamp((dot(NORMAL,LIGHT)+.21)*.83,0.,1.);
	float spec=max(0.,dot(NORMAL,normalize(LIGHT+VIEW)));
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*diffuse/PI;
	SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*(.123*pow(spec,27.)+.63*pow(spec,160.))*(1.-ROUGHNESS);
}
