shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled;

#include "res://shaders/return/flow_noise.gdshaderinc"

uniform float sap_time;
uniform float strength;
varying vec3 bark;

void vertex() {
	bark = VERTEX;
}

void fragment() {
	// Narrow forks follow the grain, with a slower wash rising from the foot.
	vec2 p = vec2(bark.x + bark.z * 0.63, bark.y);
	float grain = flow_noise(p * vec2(5.1, 1.65) + bark.z);
	float vein = 1.0 - smoothstep(0.012, 0.084, abs(grain - 0.52));
	float rise = fract((p.y + grain * 0.45) * 0.34 - sap_time * 0.57);
	float wave = smoothstep(0.04, 0.34, rise) * (1.0 - smoothstep(0.34, 0.63, rise));
	ALBEDO = mix(vec3(0.23,0.68,0.05), vec3(0.69,1.0,0.085), vein);
	ALPHA = strength * (0.095 + wave * 0.24 + vein * (0.47 + wave * 0.19));
}
