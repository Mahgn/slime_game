shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

uniform vec2 drift;
uniform vec3 weather;
uniform float wind;

void vertex() {
	// All four corners use the same phase. Wind pushes the foot of the
	// streak downwind, with a much slower drift in the fine distant rain.
	vec2 view = vec2(1280.0,720.0);
	vec2 span = view + vec2(96.0);
	float near = COLOR.r;
	float phase = COLOR.g*6.28318;
	float gust = sin(wind*1.14) + 0.6*sin(wind*2.7 + phase);
	float slant = 0.17 + COLOR.b*0.19 + gust*0.052;
	float speed = (175.0 + near*542.0) * (0.75 + COLOR.g*0.49);
	vec2 center = (VERTEX.xy-UV)*span/view;
	center -= drift*view*(0.24+near*0.53);
	center += vec2(-0.17-COLOR.b*0.19,1.0)*wind*speed;
	center.x += (4.0+near*12.0)*cos(wind*1.14) + 3.2*cos(wind*2.7+phase);
	center = mod(center,span) - vec2(48.0);
	float half_length = (3.3+near*16.0)*(0.71+COLOR.b*0.62);
	vec2 pos = center + vec2(-slant,1.0)*UV.y*half_length + vec2((0.79+near*0.69)*UV.x,0.0);
	POSITION = vec4((pos/view-0.5)*vec2(2.0,2.0), CLIP_SPACE_FAR + 0.0002, 1.0);
	float blink = 0.73 + 0.24*sin(wind*3.1 + phase*4.2);
	COLOR = vec4(0.68,0.82,1.0,(0.18+0.42*near)*weather.z*COLOR.a*blink);
}

void fragment() {
	float body = (1.0-smoothstep(0.0,1.0,abs(UV.x))) * smoothstep(-1.0,0.64,UV.y);
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * body*(1.0-smoothstep(0.61,1.0,UV.y));
}
