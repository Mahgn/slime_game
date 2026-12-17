shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float charge;
uniform vec2 center;
uniform bool sheltered;
varying vec2 ground;

void vertex() {
	ground = center + VERTEX.xz;
}

void fragment() {
	// The outer seam stays on the hit radius. Six petals fold inward.
	vec2 p = (UV - 0.5) * 2.4;
	float r = length(p);
	if (r > 1.06) {
		discard;
	}
	float a = atan(p.y,p.x + 0.00001);
	float t = clamp(charge,0.0,1.0);
	float rim = 1.0-smoothstep(0.012,0.052,abs(1.0-r));
	float lobes = 0.5+0.5*cos(6.0*a-1.6*t+0.42*sin(4.0*a+t));
	float wave = (0.32+0.59*lobes)*(1.0-t*t);
	float petals = 1.0-smoothstep(0.008,0.085,abs(wave-r));
	float sparks = smoothstep(0.53,1.0,cos(14.0*a-5.0*t)) * rim;
	float field = (0.18 + 0.21*t)*(1.0-smoothstep(0.86,1.0,r));
	vec3 hue = sheltered ? vec3(0.10,0.95,0.69) : vec3(0.54,0.19,1.0);
	ALBEDO = mix(hue,vec3(1.0,0.91,1.0),0.38*rim + 0.56*sparks + 0.60*petals*t);
	float shore = length(ground/vec2(7.55,ground.y<0.0 ? 9.18 : 7.72));
	ALPHA = clamp(field + 0.90*rim + 0.65*petals,0.0,1.0)*(1.0-smoothstep(0.97,1.0,shore));
}
