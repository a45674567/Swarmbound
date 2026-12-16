shader_type spatial;
render_mode cull_disabled, unshaded, depth_prepass_alpha;
float vein(vec2 p,vec2 a,vec2 b){
	vec2 d=b-a;
	return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.,1.));
}
void fragment(){
	vec2 p=UV;
	// Radial, medial and cross veins meet at the same points as the wing flexes.
	float v=abs(p.y-.42+.12*sin(p.x*3.14));
	float costa=min(p.y,1.-p.y);
	float cells=vein(p,vec2(.05,.47),vec2(.49,.64));
	cells=min(cells,vein(p,vec2(.49,.64),vec2(.86,.69)));
	cells=min(cells,vein(p,vec2(.86,.69),vec2(.99,.45)));
	cells=min(cells,vein(p,vec2(.49,.64),vec2(.58,.3)));
	cells=min(cells,vein(p,vec2(.86,.69),vec2(.78,.345)));
	cells=min(cells,vein(p,vec2(.75,.68),vec2(.78,1.)));
	cells=min(cells,vein(p,vec2(.58,.3),vec2(.73,.0)));
	float d=min(min(costa*.38,v*.69),cells);
	float edge=1.-smoothstep(.003,.012+min(.012,fwidth(d)),d);
	float sheen=.5+.5*sin(p.x*8.+p.y*4.+dot(NORMAL,VIEW)*4.);
	ALBEDO=mix(vec3(.56,.85,.94),vec3(1.,.9,.74),sheen)+edge*.23;
	ALPHA=.39+edge*.5+.18*sheen;
}
