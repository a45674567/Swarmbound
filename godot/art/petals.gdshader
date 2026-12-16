shader_type spatial;
render_mode cull_disabled;
void fragment(){
	float vein = UV.y+.026*sin(UV.x*4.+UV.y*8.);
	float rib = pow(abs(sin(vein*32.)),6.);
	float streak = pow(abs(sin(vein*89.)),4.);
	float falloff = smoothstep(.04,.59,UV.x);
	vec3 tint = mix(vec3(.86,.42,.08),vec3(1.,.94,.96),falloff);
	tint += vec3(.07,.02,.005)*smoothstep(.72,1.,UV.x);
	ALBEDO = COLOR.rgb*.83*tint*(.96+rib*.064-.052*streak);
	EMISSION = ALBEDO*.095;
	ROUGHNESS = .64;
}
