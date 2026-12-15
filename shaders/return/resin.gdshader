shader_type spatial;
render_mode unshaded;
uniform float wind;
varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	float depth = smoothstep(.10,.94,dot(normalize(NORMAL),normalize(VIEW)));
	float glow = .67*depth + .20*smoothstep(.86,1.72,height) + .065*sin(2.6*wind+height*2.);
	ALBEDO = mix(vec3(1.,.32,.055),vec3(1.,.94,.45),glow);
}
