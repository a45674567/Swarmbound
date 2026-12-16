shader_type spatial;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform int count = 0;
uniform vec2 swimmers[12];
varying vec2 field;
varying float bottom;

void vertex() {
	field = VERTEX.xz;
	bottom = VERTEX.y;
	VERTEX.y = -.21;
	NORMAL = vec3(0.,1.,0.);
}

void fragment() {
	// The submerged mesh doubles as bathymetry, no screen or depth reads.
	float depth = max(0.,-.21-bottom);
	vec2 drift = TIME*vec2(.013,.009);
	vec3 grit = texture(weather,field*.19).rgb;
	vec3 tide = texture(weather,field*.11+drift).rgb;
	vec2 q = field*vec2(2.9,4.3)+vec2(.43,-.62)*TIME;
	vec2 waves = sin(q+cos(q.yx+vec2(.5*TIME,0.))*.62);
	float foam = 0.;
	for (int i=0;i<12;i++) {
		if (i>=count) {break;}
		float d=length(field-swimmers[i]);
		foam+=max(0.,sin(d*16.-TIME*6.))*(1.-smoothstep(.19,1.27,d));
	}
	if (UV.x>.005) {discard;}
	float shore = smoothstep(.0,.39,depth+.036*grit.b);
	float deep = smoothstep(.19,.55,depth);
	vec3 mud = vec3(.54,.40,.25)*COLOR.r;
	vec3 shallows = mix(mud,vec3(.48,.62,.47),smoothstep(.0,.105,depth));
	vec3 sky = mix(shallows,vec3(.29,.70,.65),shore);
	vec3 stream = mix(sky,vec3(.12,.46,.55),deep);
	float caustic = 1.-smoothstep(.0,.11,abs(waves.x+waves.y+tide.r-.5));
	stream += (.24*(grit.r-.47)+caustic*.12)*(1.-deep*.54);
	stream += .28*foam+.055*(1.-smoothstep(.0,.022,abs(depth-.029+tide.b*.01)));
	ALBEDO = stream;
	ROUGHNESS = .41;
	SPECULAR = .29;
	NORMAL = normalize(NORMAL+vec3(waves*.073,0.));
	float light = smoothstep(.963,.99,waves.x*waves.y)*shore;
	EMISSION = (vec3(.09,.18,.15)+.64*light)*stream;
}
