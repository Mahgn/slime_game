uniform vec2 drift;
uniform float wind;
uniform float evening = 0.0;
uniform vec3 weather = vec3(0.0);

#define CLOUD_LATTICE
uniform sampler2D cloud_lattice : filter_nearest, repeat_disable;
#include "res://shaders/return/flow_noise.gdshaderinc"

// Broad banks stay in the shot throughout the climb. The ripples are
// sampled in world space so they move with the camera, including on return.
float billows(vec2 p) {
	float hill = flow_noise(p);
	p += vec2(0.61,-0.36)*hill;
	float curl = flow_noise(p*2.35);
	float fringe = flow_noise(mat2(vec2(4.53,2.77),vec2(-2.77,4.53))*p);
	float puff = flow_noise(p*12.7);
	return hill*0.52+curl*0.28+fringe*0.14+puff*0.06-0.5;
}

vec3 cloudscape(vec2 uv) {
	vec2 ratio = vec2(16.0/9.0,1.0);
	vec2 a = (uv+drift*0.145)*ratio - vec2(wind*0.003,0.0);
	vec2 b = (uv+drift*0.64)*ratio - vec2(wind*0.009,0.0);
	float swell = billows(a*vec2(3.2,5.6)+vec2(1.64,4.31));
	float fold = billows(b*vec2(4.6,7.9)+vec2(0.2,3.6));
	float curl = flow_noise(b*vec2(3.75,16.3)+vec2(4.2,2.16))-0.5;
	float depth = smoothstep(-0.09,0.99,uv.y+swell*0.26+fold*0.14);
	vec3 high = vec3(0.40,0.67,0.73)+evening*vec3(0.29,-0.105,-0.063);
	vec3 low = vec3(0.041,0.117,0.21)+evening*vec3(0.054,-0.035,0.045);
	high += weather.x*vec3(-0.034,-0.07,0.086)+weather.y*vec3(-0.13,0.064,0.01);
	high = mix(high,vec3(0.31,0.32,0.51),weather.z);
	low += weather.x*vec3(0.075,0.018,0.067)+weather.y*vec3(-0.02,0.039,0.02);
	vec3 sky = mix(high,low,depth);
	float sun = max(0.0,1.0-length((uv-vec2(0.18,-0.065))*vec2(1.32,1.53)));
	vec3 gold = mix(vec3(0.32,0.205,0.092),vec3(0.132,0.091,0.146),weather.z+weather.x*0.6);
	sky += gold*sun*sun;

	float top = uv.y+0.67*swell+0.17*fold+0.055*curl;
	float lower = uv.y+0.60*fold+0.20*swell+0.085*curl;
	float clouds = smoothstep(0.10,0.21,top)-smoothstep(0.21,0.48,top);
	float lip = smoothstep(0.16,0.204,top)-smoothstep(0.204,0.28,top);
	float foam = smoothstep(0.46,0.54,lower)-smoothstep(0.54,0.76,lower);
	float edge = smoothstep(0.465,0.514,lower)-smoothstep(0.514,0.56,lower);
	vec3 light = vec3(0.108,0.125,0.134)+evening*vec3(0.051,-0.04,0.006);
	light += weather.y*vec3(0.0,0.046,0.021)+weather.x*vec3(0.05,0.027,0.065);
	sky += light*(clouds*0.77+lip*0.38+foam+edge*0.42)*(1.0-0.36*weather.z);
	sky += vec3(0.036,0.066,0.086)*smoothstep(0.68,0.95,lower)*(1.0-depth*0.7);
	return sky;
}
