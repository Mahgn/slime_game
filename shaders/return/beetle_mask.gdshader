shader_type spatial;
render_mode unshaded;

// The eyes sit in the dark recess under the folded lip of the hood.
// UVs on the head are the azimuth and ring number of that surface.
uniform int part = 0;
uniform bool terrace = false;
uniform float flash = 0.0;
uniform float alert = 0.0;
uniform float fall = 0.0;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

float edge(float d) {
	float aa = max(0.001, 0.6 * fwidth(d));
	return 1.0 - smoothstep(-aa, aa, d);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 key = normalize(vec3(-0.57, 0.78, 0.33));
	float sun = dot(n, key);
	float lit = smoothstep(-0.56, 0.94, sun);
	float shine = pow(max(0.0, dot(n, normalize(key + VIEW))), 28.0);
	float rim = 1.0 - max(0.0, dot(n, VIEW));
	vec3 dark = vec3(0.061, 0.052, 0.116);
	vec3 bark = terrace ? vec3(0.28, 0.15, 0.34) : vec3(0.38, 0.13, 0.19);
	vec3 top = terrace ? vec3(0.71, 0.22, 0.38) : vec3(0.83, 0.29, 0.19);
	vec3 metallic = mix(vec3(0.49, 0.20, 0.106), vec3(1.0, 0.79, 0.36), lit);
	vec3 col = mix(dark, bark, 0.67 * lit);
	float amber = 0.0;
	if (part == 0) {
		float a = abs(UV.x);
		float y = UV.y;
		float brow = smoothstep(6.6, 7.0, y);
		float split = 1.0 - smoothstep(0.02, 0.18, a);
		float grove = abs(a - 0.96 + 0.094 * (y - 8.0));
		vec3 cover = mix(dark, bark, smoothstep(-0.72, 0.38, sun));
		cover = mix(cover, top, lit * (0.27 + 0.48 * smoothstep(7.0, 10.1, y)));
		cover *= 1.0 - 0.34 * smoothstep(11.0, 13.0, y);
		cover *= 1.0 - 0.31 * (1.0 - smoothstep(0.0, 0.09, grove)) * (1.0 - smoothstep(8.7, 11.6, y));
		cover += vec3(0.18, 0.073, 0.04) * split;
		float lip = abs(y - 7.25) - 0.36 + 0.21 * cos(4.0 * a);
		float seed = a * 4.9 + abs((y - 9.0) * 0.62) - 1.0;
		float gold = max(edge(seed), edge(lip) * (1.0 - smoothstep(0.9, 1.55, a)));
		col = mix(col, mix(cover, metallic, gold), brow);
		col *= 1.0 - 0.38 * smoothstep(3.0, 6.1, y) * (1.0 - brow);
		// Almond eyes narrow into slits when the beetle settles.
		float x = (a - 0.71) / 0.431;
		float h = (y - 4.37 - 0.42*x + 0.12*x*x) / (0.87 + 0.23 * alert);
		float contour = abs(h) + 0.78 * x*x + 0.22 * abs(x);
		col = mix(col, dark * 0.46, edge(contour - 1.63));
		amber = edge(contour - 1.0 + 0.93*fall) * (1.0 - fall);
		vec3 honey = mix(vec3(1.0,0.43,0.083), vec3(1.0,0.984,0.68), smoothstep(-0.84,0.8,h+0.21-x*0.37));
		col = mix(col, honey, amber);
	} else if (part == 1) {
		float y = local_point.y + 0.82 * local_point.x;
		float plate = 1.0 - smoothstep(0.232, 0.257, y);
		col = mix(col, mix(bark*0.51, top*0.75, lit), plate);
		col = mix(col, metallic, edge(abs(y-0.18) - 0.027) * 0.85);
		col *= 1.0 - 0.51 * smoothstep(0.53, 1.0, y);
	} else {
		float z = local_point.z;
		vec3 tip = mix(metallic, vec3(1.0, 0.92, 0.72), smoothstep(0.142,0.31,z)*0.82);
		col = mix(col, tip, smoothstep(0.079, 0.148, z+0.29*local_point.y));
	}
	col += vec3(0.23,0.15,0.11) * shine + vec3(0.16,0.083,0.15) * rim*rim;
	col = mix(col, dark, 0.51*smoothstep(0.65, 1.0, rim)*(1.0-amber));
	col = mix(col, vec3(1.0, 0.89, 0.73), flash*0.57);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(max(col, vec3(0.0)), vec3(2.2));
}
