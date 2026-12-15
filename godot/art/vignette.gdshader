shader_type canvas_item;
uniform float dawn = 0.0;
uniform bool night = false;
void fragment() {
	vec2 p = UV - 0.5;
	float edge = smoothstep(.085,.51,dot(p,p));
	float beam = .5+.5*sin((UV.x+UV.y*.4)*23.);
	float light = (1.-smoothstep(.0,.83,length(UV-vec2(.73,-.08))))*(.15+.09*beam);
	vec4 shade = night ? vec4(.05,.016,.17,.15+edge*.51) : vec4(.12,.031,.004,.013+edge*.53);
	COLOR = mix(shade,night ? vec4(.47,.36,.91,.29) : vec4(1.,.75,.37,.37),light + dawn*.4);
}
