shader_type spatial;
uniform sampler2D albedo : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 clay : source_color = vec3(.73,.49,.31);
uniform vec3 moss : source_color = vec3(.38,.48,.13);
uniform float sand;
varying vec2 field;

void vertex() {
	field = VERTEX.xz;
}

void fragment() {
	// Vertex paint stores contact shade, path wear, growth and canopy light.
	vec2 base = field/8.3;
	mat2 spin = mat2(vec2(.8,.6),vec2(-.6,.8));
	vec2 fine = spin*base*1.74;
	vec3 large = texture(weather,base*.37+vec2(.2,.57)).rgb;
	vec3 dirt = texture(albedo,base).rgb;
	vec3 normal_rough = texture(relief,base).rgb;
	vec3 pore = texture(weather,base).rgb;
	vec3 grain = texture(weather,fine).rgb;
	vec3 details = texture(relief,fine).rgb;
	vec3 dust = texture(albedo,fine).rgb;
	float wear = COLOR.g + .21*(large.b-.5)+.14*(pore.r-.45);
	float path = smoothstep(.13,.97,wear);
	float bank = smoothstep(.02,.34,wear)*(1.-smoothstep(.34,.83,wear));
	float grit = mix(.22,.64,path)+.12*sand;
	vec3 mineral = mix(dirt,dust,grit)-vec3(.698,.454,.283);
	vec3 ground = clay + mineral*mix(1.28,.72,path)*mix(1.,.72,sand);
	ground *= mix(.77,1.0-.065*sand,path) + .13*(large.r-.48) - bank*(.13+.13*grain.g);
	ground += vec3(.013,.03,.028)*path;
	// Moss grows on the high crumbling shoulders. The mineral height field
	// erodes its outline down to individual grains at close range.
	float bed = .52*large.b+.28*pore.b+.20*grain.r+COLOR.b*.37;
	float growth = smoothstep(.642,.87,bed)*(1.-sand)*(1.-smoothstep(.01,.65,path));
	vec3 moss_tint = moss*(.56+.58*grain.b+.25*pore.r)+mineral*.72;
	ground = mix(ground,moss_tint,growth);
	float wet = 1.-smoothstep(.0,1.37,UV.x+.18*(grain.b-.5));
	ground = mix(ground,ground*vec3(.66,.69,.76),wet);
	// Soft, directional wind ripples run through exposed desert sand.
	float dune = sin(field.y*20.+field.x*3.+large.r*8.+pore.r*.9);
	float ripple = sand*(1.-path*.83)*(1.-wet);
	ground *= 1.+dune*.046*ripple;
	vec2 bump = mix(normal_rough.xy-.5, transpose(spin)*(details.xy-.5), grit);
	bump *= (mix(1.29,.49,path)+.35*bank)*(1.-.39*sand);
	bump.y += dune*.073*ripple;
	vec3 slope = vec3(bump.x,0.,bump.y);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX*vec4(slope,0.)).xyz);
	ROUGHNESS = mix(mix(normal_rough.z,details.z,grit),.36,wet);
	float ao = mix(pore.g,grain.g,grit);
	// Warm shafts of sun and cool indirect light under the canopy.
	vec3 sky = mix(vec3(.75,.79,.86),vec3(1.03,1.01,.99),COLOR.a);
	ALBEDO = ground * sky * COLOR.r * ao;
}
