shader_type spatial;
render_mode unshaded;

uniform vec3 shade;
uniform vec3 paint;
uniform vec3 light;
uniform float glaze = 0.3;
uniform float flash = 0.0;
uniform float side = 1.0;
uniform bool terrace = false;
varying vec3 shell;

void vertex() {
	shell = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 key = normalize(vec3(-0.57, 0.78, 0.33));
	float sun = dot(n, key);
	float shine = max(0.0, dot(n, normalize(key + VIEW)));
	float turn = 1.0 - max(0.0, dot(n, VIEW));

	// A curved leaf and a pair of seed spots grow from the outer rim.
	// The narrower terrace beetles carry the fork on the inner half too.
	float t = -shell.z + side * 0.012;
	float x = side * shell.x;
	float fleck = 0.003 * sin(61.0 * t + 23.0 * x) * cos(37.0 * x);
	float vein = 0.184 - 0.24 * t - 0.42*t*t + 0.017 * sin(11.0 * t);
	float bend = (terrace ? abs(x) : x) - vein + fleck;
	float taper = smoothstep(-0.15, 0.046, t) * (1.0 - smoothstep(0.047, 0.37, t));
	float stroke = abs(bend) - 0.066 * taper;
	float aa = max(fwidth(stroke) * 0.57, 0.002);
	float vane = (1.0 - smoothstep(-aa, aa, stroke))*smoothstep(0.01, 0.3, taper);
	float cut = abs(bend + 0.018 - 0.128*t) - 0.009;
	vane *= 1.0 - (1.0 - smoothstep(-aa, aa, cut)) * smoothstep(0.021, 0.147, t);
	float pupil = length(vec2(x - 0.193, t + 0.154) * vec2(0.88, 1.18)) + fleck;
	float moon = length(vec2(x - 0.102, t + 0.232));
	float spot = min(pupil - 0.051, moon - 0.021);
	float mask = 1.0 - smoothstep(-aa, aa, spot);
	float edge = smoothstep(0.13, 0.31, x);
	vec3 base = mix(paint, vec3(0.78, 0.31, 0.15), 0.33 * edge);
	vec3 col = mix(shade, base, smoothstep(-0.66, 0.22, sun));
	col = mix(col, light, 0.87 * smoothstep(0.0, 0.97, sun));
	col = mix(col, shade, 0.57 * (1.0 - smoothstep(0.015,0.038,spot)));
	col *= 1.0 - 0.21*(1.0 - smoothstep(0.0,0.056,abs(x)));
	vec3 gold = terrace ? vec3(1.0, 0.82, 0.51) : vec3(1.0, 0.67, 0.24);
	col = mix(col, gold, max(vane*0.94, mask) * (0.78 + 0.21 * sun));
	col *= 1.0 - 0.49 * smoothstep(0.23, 0.54, t);
	col += glaze * (vec3(1.0, 0.72, 0.56) * pow(shine, 29.0) + vec3(0.34, 0.27, 0.41) * turn * turn);
	col = mix(col, shade, 0.72 * smoothstep(0.68, 0.96, turn));
	col = mix(col, vec3(1.0, 0.89, 0.73), flash * 0.54);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(max(col, vec3(0.0)), vec3(2.2));
}
