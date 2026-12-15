shader_type canvas_item;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float dawn = 0.0;
uniform bool night = false;
uniform bool forest = false;
uniform bool pond = false;
void fragment() {
	vec3 col = textureLod(scene, SCREEN_UV, 0.0).rgb;
	vec3 soft = textureLod(scene, SCREEN_UV, 2.4).rgb;
	vec3 haze = textureLod(scene, SCREEN_UV, 4.5).rgb;
	vec2 p = UV - .5;
	float edge = smoothstep(.08,.46,dot(p,p));
	float light = 1.-smoothstep(.0,.85,length(UV-vec2(.69,-.12)));
	vec3 glow = max(soft-.54,0.)*.23 + max(haze-.46,0.)*.18;
	col = mix(col,soft, .058+edge*.18)+glow;
	col *= 1.-edge*.46;
	if (night) {
		col = col*vec3(.83,.81,.95)+vec3(.105,.036,.15)*(light+edge+.28);
	} else if (forest) {
		col *= vec3(.87,.86,.76);
		col += vec3(.09,.054,.007)*light;
	} else if (pond) {
		col = mix(col,vec3(.9,.87,.72),.11+light*.11);
	} else {
		col += vec3(.98,.60,.25) * (.025+light*.075);
	}
	col = mix(col,vec3(dot(col,vec3(.3,.59,.11))),.09);
	col = mix(col,night ? vec3(.53,.38,.83) : vec3(.89,.48,.79),dawn*.25);
	COLOR = vec4(col,1.);
}
