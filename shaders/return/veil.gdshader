shader_type canvas_item;
render_mode unshaded;
uniform float wind;
uniform vec2 drift;
void fragment() {
	float edge = smoothstep(.21,.76,length((UV-vec2(.5,.46))*vec2(.88,1.)));
	float x = (UV.x+drift.x*.42)+UV.y*.44;
	float ray = .6*sin(x*22.+wind*.17)+.24*sin(x*54.-wind*.08)+.15*sin(x*120.+wind*.31)+.13*sin(x*176.-wind*.33);
	float lit = smoothstep(.05,.94,ray)*.17*pow(1.-UV.y,1.9);
	vec3 cold = vec3(.016,.039,.127);
	float shade = .64*edge;
	COLOR = vec4(mix(cold,vec3(1.,.87,.6),lit/max(.0001,shade+lit)),shade+lit);
}
