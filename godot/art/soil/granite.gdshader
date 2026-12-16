shader_type spatial;
uniform sampler2D albedo : repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform vec3 moss : source_color;
uniform float sand;
uniform bool bark = false;
varying vec3 field;
varying float height;

void vertex() {
	height = VERTEX.y;
	field = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	// Two slanted projections break up the silhouette of non-uniform stones.
	vec2 uv = (field.xz+field.y*vec2(.67,-.83))/4.1;
	vec3 paint = texture(albedo,uv).rgb;
	vec3 mineral = texture(weather,uv).rgb;
	vec3 detail = texture(relief,uv).rgb;
	vec3 grit = texture(weather,(field.xy+field.z*vec2(.43,.2))*.37).rgb;
	vec3 surface = COLOR.rgb+(paint-vec3(.698,.454,.283))*.83;
	surface += .072*(grit.r-.5)+.066*(mineral.b-.5);
	float seam = abs(sin(field.y*13.+field.x*2.+field.z*1.8+grit.b*.47+mineral.r));
	surface += .048*smoothstep(.9,.99,seam);
	float growth = smoothstep(.57,.89,mineral.b*.59+grit.b*.5-height*.41)*(1.-sand);
	surface = mix(surface, moss*(.5+.61*grit.b),growth);
	float contact = bark ? .9 : mix(.49,1.,smoothstep(-.16,.63,height));
	ALBEDO = surface * mineral.g * contact;
	ROUGHNESS = detail.b;
	NORMAL = normalize(NORMAL+vec3(detail.xy-.5,0.)*.75);
}
