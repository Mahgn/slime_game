shader_type spatial;
render_mode cull_disabled;

uniform vec4 pigment : source_color = vec4(0.0);
uniform vec4 sap : source_color = vec4(0.0);
uniform float energy = 0.0;
uniform float roughness = 1.0;
uniform float specular = 0.5;
uniform bool bud = false;
uniform bool bile = false;
uniform float wind = 0.0;
uniform float elapsed = 0.0;
uniform vec3 impact;
uniform float reach;
uniform float progress = 0.0;
varying vec3 wood;

#include "res://shaders/return/flow_noise.gdshaderinc"

void vertex() {
	wood = VERTEX;
}

void fragment() {
	// A fixed field follows the grain through all five surfaces. The acid
	// eats each point once, without flickering holes as the wave advances.
	vec2 grain = wood.xy + wood.z * vec2(0.61, -0.39);
	float curl = flow_noise(grain * vec2(3.9, 2.2));
	grain.x += 0.125 * (curl - 0.5);
	float pores = flow_noise(grain * vec2(12.4, 8.3));
	float d = distance(wood, impact);
	float warp = 0.72 * (curl - 0.5) + 0.28 * (pores - 0.5);
	// Taper the displacement at both ends so the hit starts at the contact
	// point and even a distant thorn is gone by the last frame.
	float rim = d + warp * min(0.51, min(d, reach-d)) - progress * reach;
	if (rim <= 0.0) {
		discard;
	}

	vec3 glow = sap.rgb * energy;
	if (bud) {
		float depth = smoothstep(0.10, 0.94, dot(normalize(NORMAL), normalize(VIEW)));
		float pulse = 0.67 * depth + 0.20 * smoothstep(0.86, 1.72, wood.y)
			+ 0.065 * sin(2.6 * (wind + elapsed) + wood.y * 2.0);
		glow = mix(vec3(1.0, 0.32, 0.055), vec3(1.0, 0.94, 0.45), pulse);
	}

	float width = mix(0.068, 0.159, pores) * (bile ? 1.85 : 1.0);
	float heat = 1.0 - smoothstep(0.018, 1.58 * width, rim);
	float lime = 1.0 - smoothstep(0.0, width, rim);
	vec3 edge = mix(vec3(0.98, 0.55, 0.12), vec3(0.76, 1.0, 0.24), lime);
	if (bile) {
		edge = mix(vec3(0.13, 0.59, 0.04), vec3(0.67, 1.0, 0.085), lime);
	}
	edge += vec3(0.21, 0.10, 0.37) * lime * lime;
	ALBEDO = pigment.rgb * (1.0 - heat);
	ROUGHNESS = roughness;
	SPECULAR = bud ? 0.0 : specular * (1.0 - heat);
	EMISSION = mix(glow, edge, heat);
}
