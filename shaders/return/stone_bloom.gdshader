shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float flash = 0.0;
uniform float charge = 0.0;
uniform float fallen = 0.0;
uniform float pulse = 0.0;

// RGB is painted in sRGB. UV.x follows the growth axis, UV.y separates
// bark and foliage (0), amethyst (1), the seed (2) and amber eyes (3).
void fragment() {
	vec3 n = normalize(NORMAL);
	if (dot(n, VIEW) < 0.0) n = -n;
	vec3 key = normalize(vec3(-0.57, 0.78, 0.33));
	float slope = smoothstep(-0.68, 0.97, dot(n, key));
	float spec = max(0.0, dot(n,normalize(key+VIEW)));
	vec3 col = COLOR.rgb * mix(vec3(0.63,0.64,0.84), vec3(1.09,1.10,1.06), slope);
	if (UV.y > 2.5) {
		col = mix(COLOR.rgb, vec3(1.0,0.99,0.68), 0.68*charge);
		col = mix(col, vec3(0.15,0.10,0.24), fallen);
	} else if (UV.y > 0.5) {
		float seed = step(1.5, UV.y);
		float band = 1.0-smoothstep(0.0, 0.14, abs(UV.x-1.08*charge));
		col += vec3(0.29,0.34,0.44)*pow(spec,14.0);
		col += vec3(0.15,0.09,0.17)*seed*(0.27+pulse);
		col = mix(col, vec3(1.0,0.49,0.41), charge*(0.58-0.32*UV.x));
		col += vec3(0.48,0.38,0.23)*charge*(band+seed*0.35);
		col *= 1.0 - fallen*(0.34-0.37*seed);
	}
	col = mix(col, vec3(1.0,0.89,0.73), flash*0.57);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(max(col, vec3(0.0)), vec3(2.2));
}
