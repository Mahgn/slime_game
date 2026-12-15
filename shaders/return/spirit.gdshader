shader_type spatial;
render_mode unshaded;

// Colours are specified in the painted ramp's sRGB space. Light direction
// stays in view space, so the small faces read even under a dark canopy.
uniform vec3 shade;
uniform vec3 paint;
uniform vec3 light;
uniform float glaze = 0.0;
uniform float flash = 0.0;
uniform float pulse = 0.0;
uniform bool blade = false;
uniform bool venom = false;
uniform float flare = 0.0;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

float droplet(vec2 point, vec2 center, float size) {
	return 1.0 - smoothstep(size*0.52, size, distance(point, center));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 eye = normalize(VIEW);
	vec3 key = normalize(vec3(-0.57, 0.78, 0.33));
	float facing = max(0.0, dot(n, eye));
	float turn = 1.0 - facing;
	float sun = dot(n, key);
	float shine = max(0.0, dot(n, normalize(key + eye)));
	float border = smoothstep(0.64, 0.96, turn);
	vec3 col = mix(shade, paint, smoothstep(-0.62, 0.16, sun));
	col = mix(col, light, 0.8 * smoothstep(0.02, 0.96, sun));
	col += light * (0.18 * turn * turn + 0.36 * pow(shine, 30.0)) * glaze;
	col = mix(col, shade * 0.75, border * 0.58);
	if (blade) {
		float rib = 1.0 - smoothstep(0.01, 0.13, abs(UV.y));
		col = mix(col, light, 0.36 * smoothstep(0.15, 1.0, UV.x) + 0.52 * rib);
		float vein = abs(fract(3.0*UV.x - 0.78*abs(UV.y)) - 0.5);
		float fans = (1.0-smoothstep(0.0, 0.067, vein)) * (1.0-smoothstep(0.2, 0.81, abs(UV.y)));
		col = mix(col, light, 0.21*fans + 0.13*smoothstep(0.0, 0.65, UV.y));
		col = mix(col, shade, 0.39*(1.0-smoothstep(0.08, 0.76, UV.x)) + 0.14*step(0.0, UV.y));
		col = mix(col, light, 0.41*rib*smoothstep(0.0, 0.34, UV.x));
	}
	if (venom) {
		// Darken where the sac meets the shell. Let the moving light come
		// through in uneven patches as the abdomen fills.
		vec3 p = local_point;
		float swell = 0.5 + 0.5*sin(5.3*p.x + 2.7*p.z + pulse);
		float fold = p.z + 0.31*p.x*p.x + 0.12*swell;
		float crease = 1.0 - smoothstep(0.0, 0.088, abs(fold+0.38));
		float core = smoothstep(-0.32, 0.75, facing + 0.18*sun + 0.21*p.y - 0.27);
		float heat = core*(0.66 + 0.42*flare + 0.19*swell);
		col = mix(vec3(0.11, 0.21, 0.12), paint, heat);
		col = mix(col, light, smoothstep(0.71, 1.22, heat) * (0.84 - 0.37*crease));
		col *= 1.0 - 0.26*crease;
		col += light * (0.26*smoothstep(0.51, 0.86, turn) + 0.24*pow(shine, 6.0));
		col += vec3(0.42, 0.38, 0.53) * (droplet(n.xy, vec2(-0.31,0.51), 0.18)
			+ droplet(n.xy, vec2(-0.04,0.61), 0.085));
	}
	col = mix(col, vec3(1.0, 0.89, 0.73), flash * 0.57);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(max(col, vec3(0.0)), vec3(2.2));
}
