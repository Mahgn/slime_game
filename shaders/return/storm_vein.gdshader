shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec2 heart;
uniform float radius;
// Local clock, visibility, transfer from petal veins to the rim.
uniform vec3 state;
varying vec3 blade;

void vertex() {
	blade = VERTEX;
}

void fragment() {
	vec2 p = (blade.xz - heart) / radius;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float lobes = 0.5 + 0.5*cos(6.0*a + 0.42*sin(4.0*a));
	float vein = abs(r - (0.25 + 0.49*lobes));
	float ink = 1.0 - smoothstep(0.005, max(0.05, fwidth(vein)), vein);
	float glow = 1.0 - smoothstep(0.0, 0.14, vein);
	float edge = 1.0 - smoothstep(0.0, 0.07, abs(length(blade.xz)/radius - 0.94));
	float pulse = 0.5 + 0.5*cos(7.0*r - state.x*4.6);
	float top = 1.0 - smoothstep(0.04, 0.09, abs(blade.y));
	float trace = (0.34*ink + 0.21*glow)*(0.67 + 0.33*pulse);
	ALBEDO = vec3(0.15, 1.0, 0.82);
	ALPHA = top*state.y*(trace*(1.0 - state.z) + state.z*(0.62*edge + 0.1*pulse));
}
