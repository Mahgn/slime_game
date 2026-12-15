shader_type spatial;
render_mode specular_disabled;

uniform float wind;

void vertex() {
	float t = wind * UV.y + UV.x;
	VERTEX.y += 0.065 * sin(t) + 0.016 * sin(1.6*t + UV.x);
}

void fragment() {
	vec3 haze = vec3(0.085,0.15,0.235);
	ALBEDO = COLOR.rgb * 0.86;
	EMISSION = haze * (0.25 + 0.47 * COLOR.b);
	ROUGHNESS = 1.0;
}
