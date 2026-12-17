shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

#include "res://shaders/return/clouds.gdshaderinc"

uniform float proximity;
uniform float strength;
uniform float front;
uniform vec2 pan;
varying vec2 world;
varying vec2 screen;

void vertex() {
	world = VERTEX.xy;
	vec2 p = world - pan*proximity;
	if (UV.x == 1.0) {
		p.x += UV.y*UV.y*(19.0+7.0*sin(wind*1.3-UV.y*5.0+world.x*0.06));
	} else if (UV.x == 2.0) {
		p.x += UV.y*1.8*sin(wind*1.3+world.x*0.024);
	}
	screen = p / vec2(1280.0,720.0);
	// Remain just in front of the current sky, including on the ascent.
	float plane = mix(CLIP_SPACE_FAR,1.0,front);
	POSITION = vec4(screen*2.0-1.0, plane+0.0003, 1.0);
}

void fragment() {
	vec2 field = world*vec2(0.008,0.022) - vec2(wind*0.055,0.0);
	float swell = flow_noise(field);
	float wisp = flow_noise(field*2.86+swell);
	float air = 0.72*swell + 0.28*wisp;
	float depth = smoothstep(0.04,0.94,screen.y+0.21*(air-0.5));
	vec3 haze = mix(vec3(0.80,0.64,0.72),vec3(0.13,0.15,0.32),depth);
	float opacity = COLOR.a;
	vec3 stone = COLOR.rgb;
	if (UV.x > 8.0) {
		// Warm silver along the upper edge of the moving mist.
		vec2 q = UV-vec2(10.0,0.0);
		float rim = (air-0.5)*0.84 + 0.31*billows(field*1.8);
		float bank = q.y + rim;
		float light = 1.0-smoothstep(0.0,0.35,abs(bank+0.12));
		stone = haze+vec3(0.21,0.18,0.23)*light;
		opacity *= (1.0-smoothstep(0.24,1.0,abs(q.x))) *
			(1.0-smoothstep(0.12,0.69,abs(bank)))*0.62;
	} else if (UV.x >= 4.0) {
		opacity *= pow(max(0.0,1.0-length(UV-vec2(5.0,0.0))),2.0)*0.65;
	} else {
		// Teal shadows, moss in the sun, bright ribbons of falling water.
		if (UV.x == 1.0) {
			float fall = flow_noise(world*vec2(0.35,0.043)-vec2(0.0,wind*6.2));
			stone *= 0.93+0.44*fall;
			opacity *= 1.0-smoothstep(0.14,0.95,UV.y);
		} else if (UV.x == 2.0) {
			stone *= vec3(1.04,1.28,1.01);
			stone += vec3(0.14,0.08,-0.05)*smoothstep(0.28,0.58,COLOR.g);
		}
		float clear = (0.18+0.61*proximity)*(1.13-0.35*air);
		stone = mix(haze,stone,clear);
		opacity *= 1.0-smoothstep(0.66,0.99,depth)*0.88;
	}
	ALBEDO = mix(haze,stone,strength);
	ALPHA = opacity*smoothstep(0.0,1.0,strength);
}
