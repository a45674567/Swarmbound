shader_type spatial;
render_mode cull_disabled;
varying vec3 local;
varying vec3 flags;
void vertex() {
	local=VERTEX;
	flags=INSTANCE_CUSTOM.rgb;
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
	vec2 cell=floor(grainUV*368.);
	float grain=fract(52.982*fract(dot(cell,vec2(.06711056,.00583715))));
	float detail=1.-smoothstep(.003,.014,length(fwidth(grainUV)));
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float glint=smoothstep(.78,.98,dot(NORMAL,normalize(vec3(-.7,.65,.16))));
	if (UV.x>.42 && UV.x<.58) {
		float seam=1.-smoothstep(.005,.032,abs(UV.y-.978));
		base=mix(base,vec3(1.,.71,.24),seam*.83);
	}
	if (UV.x>.9) {
		// Staggered ommatidia, visible only in the macro view.
		vec2 p=grainUV*214.;
		p.x+=mod(floor(p.y),2.)*.5;
		float facet=smoothstep(.21,.51,length(fract(p)-.5));
		base=vec3(.068,.043,.057)+vec3(.085,.12,.13)*facet*detail;
	}
	base *= 1.+.12*(grain-.5)*detail;
	ALBEDO=mix(base,vec3(1.,.92,.69),flags.y);
	ROUGHNESS=.32+.16*(grain-.5)*detail;
	EMISSION=base*(.072+.07*NORMAL.y)+vec3(.31,.26,.19)*edge+base*edge*.33+vec3(.73,.45,.14)*glint;
}
void light() {
	float diffuse=clamp((dot(NORMAL,LIGHT)+.25)*.79,0.,1.);
	float spec=max(0.,dot(NORMAL,normalize(LIGHT+VIEW)));
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*diffuse/PI;
	SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*(.19*pow(spec,32.)+.54*pow(spec,138.))*(1.-ROUGHNESS);
}
